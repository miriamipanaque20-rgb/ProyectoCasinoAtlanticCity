"""Recorrido de visitas, segmentación, promociones y canjes contra la base real (LocalDB con los datos demo).

A diferencia de prueba_consultas.py, estas pruebas ESCRIBEN en la base de desarrollo: registran un
cliente y una promoción con DNI y código aleatorios para poder repetirse. Para volver a los datos demo
limpios: .\\database\\desplegar_local.ps1 -Recrear
Se omiten si la base no está disponible.
"""

import random
from datetime import date, timedelta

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


def _empleado(http, gerencia: str, codigo: str) -> dict[str, str]:
    ids = {g["nombre"]: g["id_gerencia"] for g in http.get("/api/v1/catalogos/gerencias").json()}
    return _token(
        http.post(
            "/api/v1/auth/login-empleado",
            json={"id_gerencia": ids[gerencia], "codigo_empleado": codigo, "password": DEMO},
        )
    )


def _cliente(http, correo: str, password: str = DEMO) -> dict[str, str]:
    return _token(http.post("/api/v1/auth/login-cliente", json={"correo": correo, "password": password}))


def test_marketing_ingresa_a_su_vista(http):
    ids = {g["nombre"]: g["id_gerencia"] for g in http.get("/api/v1/catalogos/gerencias").json()}
    r = http.post(
        "/api/v1/auth/login-empleado",
        json={"id_gerencia": ids["Marketing"], "codigo_empleado": "EMP003", "password": DEMO},
    )
    assert r.status_code == 200 and r.json()["usuario"]["vista"] == "marketing"


def test_recalculo_a_pedido_contra_la_base(http):
    marketing = _empleado(http, "Marketing", "EMP003")
    r = http.post("/api/v1/marketing/segmentos/recalcular", headers=marketing)
    assert r.status_code == 200 and r.json()["clientes_evaluados"] >= 2
    segmentos = http.get("/api/v1/marketing/segmentos", headers=marketing).json()
    assert segmentos["ultima_ejecucion"]["origen"] == "Manual"
    filas = http.get("/api/v1/marketing/segmentos/clientes", headers=marketing).json()["items"]
    carlos = next(f for f in filas if f["nombres"] == "Carlos")
    assert carlos["segmento"] == "Oro" and carlos["afinidad"] == "Ruleta" and "gasto_90" not in carlos


def test_promocion_aprobada_avisa_y_se_canjea(http):
    sufijo = f"{random.randint(0, 9_999_999):07d}"
    servicio = _empleado(http, "Servicio al Cliente", "EMP002")
    marketing = _empleado(http, "Marketing", "EMP003")
    admin = _cliente(http, "admin@atlanticcity.pe")

    # Cliente nuevo (Bronce): 100 de bienvenida + 50 de su primera visita = 150 puntos
    correo = f"it{sufijo}@correo.pe"
    r = http.post(
        "/api/v1/clientes",
        headers=servicio,
        json={
            "dni": f"9{sufijo}",
            "nombres": "Integracion",
            "apellidos": "Prueba Canje",
            "telefono": "999000000",
            "correo": correo,
            "password": "Clave2026",
            "consentimiento": True,
        },
    )
    assert r.status_code == 201, r.text
    id_cliente = r.json()["id_cliente"]
    assert http.post(f"/api/v1/clientes/{id_cliente}/visitas", headers=servicio, json={}).status_code == 201

    # Marketing crea una promoción para Bronce de 100 puntos; Marketing no puede aprobarla
    segmentos = {
        s["segmento"]: s["id_segmento"]
        for s in http.get("/api/v1/marketing/segmentos", headers=marketing).json()["segmentos"]
    }
    hoy = date.today()
    r = http.post(
        "/api/v1/promociones",
        headers=marketing,
        json={
            "codigo": f"IT{sufijo}",
            "nombre": f"Promo integracion {sufijo}",
            "descripcion": "Prueba de integracion",
            "descuento": 10,
            "puntos_requeridos": 100,
            "cupos": 5,
            "fecha_inicio": hoy.isoformat(),
            "fecha_fin": (hoy + timedelta(days=7)).isoformat(),
            "segmentos": [segmentos["Bronce"]],
        },
    )
    assert r.status_code == 201 and r.json()["estado"] == "Borrador", r.text
    id_promocion = r.json()["id_promocion"]
    assert http.post(f"/api/v1/promociones/{id_promocion}/aprobar", headers=marketing).status_code == 403

    # El Administrador la aprueba: se activa y avisa a los clientes Bronce
    r = http.post(f"/api/v1/promociones/{id_promocion}/aprobar", headers=admin)
    assert r.status_code == 200 and r.json()["estado"] == "Activa" and r.json()["avisos"] >= 1

    # El cliente ve el aviso, canjea y su saldo baja
    cliente = _cliente(http, correo, "Clave2026")
    assert http.get("/api/v1/mi/notificaciones/no-leidas", headers=cliente).json()["no_leidas"] >= 1
    avisos = http.get("/api/v1/mi/notificaciones", headers=cliente).json()["items"]
    assert any(a["id_promocion"] == id_promocion for a in avisos)
    r = http.post(f"/api/v1/mi/promociones/{id_promocion}/canje", headers=cliente)
    assert r.status_code == 200 and r.json()["saldo"] == 50 and r.json()["cupos_disponibles"] == 4, r.text
    promo = next(
        p for p in http.get("/api/v1/mi/promociones", headers=cliente).json() if p["id_promocion"] == id_promocion
    )
    assert promo["ya_canjeada"] is True

    # Segundo canje rechazado; marcar avisos como leídos
    r = http.post(f"/api/v1/mi/promociones/{id_promocion}/canje", headers=cliente)
    assert r.status_code == 409 and r.json()["detail"] == "Ya usaste esta promoción"
    http.post("/api/v1/mi/notificaciones/leer", headers=cliente, json={})
    assert http.get("/api/v1/mi/notificaciones/no-leidas", headers=cliente).json()["no_leidas"] == 0
