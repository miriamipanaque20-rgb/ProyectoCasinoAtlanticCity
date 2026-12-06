"""Recorrido de comprobantes, importación de clientes y reportes contra la base real (LocalDB con los datos demo).

Estas pruebas ESCRIBEN en la base de desarrollo: registran comprobantes e importan clientes con números
y DNI aleatorios para poder repetirse. Para volver a los datos demo limpios:
.\\database\\desplegar_local.ps1 -Recrear
Se omiten si la base no está disponible.
"""

import csv
import io
import random
from datetime import date

import pyodbc
import pytest
from fastapi.testclient import TestClient

from aplicacion.nucleo.configuracion import obtener_configuracion
from aplicacion.principal import app


def _base_disponible() -> bool:
    try:
        pyodbc.connect(obtener_configuracion().cadena_conexion, timeout=3).close()
        return True
    except pyodbc.Error:
        return False


pytestmark = pytest.mark.skipif(not _base_disponible(), reason="Base ATLANTIC_CITY no disponible")
DEMO = "Demo2026!"


@pytest.fixture(scope="module")
def http():
    with TestClient(app) as c:
        yield c


def _token(respuesta) -> dict[str, str]:
    assert respuesta.status_code == 200, respuesta.text
    return {"Authorization": f"Bearer {respuesta.json()['access_token']}"}


def _login_empleado(http, gerencia: str, codigo: str):
    ids = {g["nombre"]: g["id_gerencia"] for g in http.get("/api/v1/catalogos/gerencias").json()}
    return http.post(
        "/api/v1/auth/login-empleado",
        json={"id_gerencia": ids[gerencia], "codigo_empleado": codigo, "password": DEMO},
    )


def _login_cliente(http, correo: str, password: str = DEMO):
    return http.post("/api/v1/auth/login-cliente", json={"correo": correo, "password": password})


def _id_cliente(http, sc, dni: str) -> int:
    filas = http.get(f"/api/v1/clientes?texto={dni}", headers=sc).json()["items"]
    return filas[0]["id_cliente"]


def test_nuevas_gerencias_ingresan_a_su_vista(http):
    assert _login_empleado(http, "Desarrollo de Negocios", "EMP004").json()["usuario"]["vista"] == "desarrollo-negocios"
    assert _login_empleado(http, "TI", "EMP005").json()["usuario"]["vista"] == "automatizacion"
    assert _login_empleado(http, "Operaciones", "EMP001").json()["usuario"]["vista"] == "automatizacion"


def test_comprobante_abona_puntos_en_la_base(http):
    sc = _token(_login_empleado(http, "Servicio al Cliente", "EMP002"))
    carlos = _id_cliente(http, sc, "74125896")
    saldo = http.get(f"/api/v1/clientes/{carlos}", headers=sc).json()["saldo"]
    numero = f"B777-{random.randint(1, 99_999_999)}"
    r = http.post(
        f"/api/v1/clientes/{carlos}/comprobantes",
        json={"tipo": "Boleta", "numero": numero, "fecha_emision": date.today().isoformat(), "total": "255.90"},
        headers=sc,
    )
    assert r.status_code == 201, r.text
    assert r.json()["puntos"] == 25 and r.json()["saldo"] == saldo + 25
    lista = http.get(f"/api/v1/clientes/{carlos}/comprobantes", headers=sc).json()
    assert any(c["numero"] == numero and c["puntos"] == 25 for c in lista)
    repetido = http.post(
        f"/api/v1/clientes/{carlos}/comprobantes",
        json={"tipo": "Boleta", "numero": numero, "fecha_emision": date.today().isoformat(), "total": "10"},
        headers=sc,
    )
    assert repetido.status_code == 409


def test_importacion_activacion_e_ingreso(http):
    operaciones = _token(_login_empleado(http, "Operaciones", "EMP001"))
    dni = str(random.randint(10_000_000, 99_999_999))
    correo = f"importado{dni}@correo.pe"
    contenido = (
        "dni;nombres;apellidos;telefono;correo\n"
        f"{dni};Rosa;Vega;987111222;{correo}\n"
        "74125896;Carlos;Ramirez Torres;987654321;cliente1@atlanticcity.pe\n"
        "40999888;Ana;Diaz;987000000;cliente2@atlanticcity.pe\n"
    )
    r = http.post(
        "/api/v1/automatizacion/importaciones",
        files={"archivo": ("inscripciones.csv", contenido.encode("utf-8"), "text/csv")},
        headers=operaciones,
    )
    assert r.status_code == 200, r.text
    resumen = r.json()
    assert (resumen["creados"], resumen["actualizados"], resumen["rechazados"]) == (1, 1, 1)
    assert resumen["errores"][0] == {"fila": 4, "dni": "40999888", "motivo": "Ese correo ya está registrado"}

    # Sin acceso hasta la activación
    assert _login_cliente(http, correo, "Sala2026").status_code == 401
    sc = _token(_login_empleado(http, "Servicio al Cliente", "EMP002"))
    id_rosa = _id_cliente(http, sc, dni)
    perfil = http.get(f"/api/v1/clientes/{id_rosa}", headers=sc).json()
    assert perfil["estado"] == "Inactivo" and perfil["saldo"] == 100 and perfil["segmento"] == "Bronce"
    activado = http.post(f"/api/v1/clientes/{id_rosa}/activar", json={"password": "Sala2026"}, headers=sc)
    assert activado.status_code == 200 and activado.json()["estado"] == "Activo"
    assert _login_cliente(http, correo, "Sala2026").status_code == 200
    otra_vez = http.post(f"/api/v1/clientes/{id_rosa}/activar", json={"password": "Sala2026"}, headers=sc)
    assert otra_vez.status_code == 409


def test_exportacion_enmascarada_y_completa(http):
    def filas(headers):
        r = http.get("/api/v1/automatizacion/exportaciones/clientes", headers=headers)
        assert r.status_code == 200
        return {f["correo"]: f for f in csv.DictReader(io.StringIO(r.content.decode("utf-8-sig")))}

    ti = filas(_token(_login_empleado(http, "TI", "EMP005")))
    admin = filas(_token(_login_cliente(http, "admin@atlanticcity.pe")))
    assert ti["cliente1@atlanticcity.pe"]["dni"] == "****5896"
    assert admin["cliente1@atlanticcity.pe"]["dni"] == "74125896"
    assert admin["cliente1@atlanticcity.pe"]["segmento"] == "Oro"


def test_reporte_de_clientes_activos(http):
    desarrollo = _token(_login_empleado(http, "Desarrollo de Negocios", "EMP004"))
    r = http.get("/api/v1/reportes/clientes-activos", headers=desarrollo)
    assert r.status_code == 200
    primero = r.json()["items"][0]
    assert primero["nombres"] == "Carlos" and primero["juego"] == "Ruleta" and "gasto" not in primero
    admin = _token(_login_cliente(http, "admin@atlanticcity.pe"))
    assert "gasto" in http.get("/api/v1/reportes/clientes-activos", headers=admin).json()["items"][0]


def test_reporte_de_promociones_refleja_un_canje(http):
    """El canje de un cliente aparece en el reporte con sus puntos y su cupo."""
    desarrollo = _token(_login_empleado(http, "Desarrollo de Negocios", "EMP004"))

    def fila(codigo):
        items = http.get("/api/v1/reportes/promociones?tamano=100", headers=desarrollo).json()["items"]
        return next((i for i in items if i["codigo"] == codigo), None)

    antes = fila("PROMO003")
    assert antes is not None
    # María (Plata) usa la promoción de bienvenida (0 puntos) si todavía no la usó
    cliente = _token(_login_cliente(http, "cliente2@atlanticcity.pe"))
    promos = http.get("/api/v1/mi/promociones", headers=cliente).json()
    promo = next(p for p in promos if p["codigo"] == "PROMO003")
    if not promo["ya_canjeada"]:
        assert http.post(f"/api/v1/mi/promociones/{promo['id_promocion']}/canje", headers=cliente).status_code == 200
        despues = fila("PROMO003")
        assert despues["canjes_periodo"] == antes["canjes_periodo"] + 1
        assert despues["cupos_usados"] == antes["cupos_usados"] + 1
    else:
        assert antes["cupos_usados"] >= 1
