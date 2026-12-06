"""Recorridos de punta a punta contra la base real (LocalDB con los datos demo).

Solo leen datos. Se omiten si la base no está disponible.
Requisito: .\\database\\desplegar_local.ps1 -Recrear
"""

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
PASSWORD_DEMO = "Demo2026!"


@pytest.fixture(scope="module")
def http():
    with TestClient(app) as c:
        yield c


def _ingresar_cliente(http, correo):
    r = http.post("/api/v1/auth/login-cliente", json={"correo": correo, "password": PASSWORD_DEMO})
    assert r.status_code == 200, r.text
    return {"Authorization": f"Bearer {r.json()['access_token']}"}


def _ingresar_empleado(http, gerencia, codigo):
    gerencias = {g["nombre"]: g["id_gerencia"] for g in http.get("/api/v1/catalogos/gerencias").json()}
    r = http.post(
        "/api/v1/auth/login-empleado",
        json={"id_gerencia": gerencias[gerencia], "codigo_empleado": codigo, "password": PASSWORD_DEMO},
    )
    assert r.status_code == 200, r.text
    return r


def test_cliente_demo_ve_su_inicio_y_sus_promociones(http):
    cabecera = _ingresar_cliente(http, "CLIENTE1@atlanticcity.pe")
    inicio = http.get("/api/v1/mi/inicio", headers=cabecera).json()
    assert inicio["perfil"]["segmento"] == "Oro"
    assert inicio["perfil"]["nombres"] == "Carlos"
    codigos = {p["codigo"] for p in inicio["promociones"]}
    assert "PROMO001" in codigos and "PROMO002" not in codigos


def test_historial_de_puntos_filtrado_por_canje(http):
    cabecera = _ingresar_cliente(http, "cliente1@atlanticcity.pe")
    r = http.get("/api/v1/mi/puntos/movimientos", params={"tipo": "Canje"}, headers=cabecera)
    assert r.status_code == 200
    assert all(m["tipo_movimiento"] == "Canje" for m in r.json()["items"])


def test_contrasena_incorrecta_contra_la_base(http):
    r = http.post("/api/v1/auth/login-cliente", json={"correo": "cliente1@atlanticcity.pe", "password": "otra"})
    assert r.status_code == 401


def test_empleado_de_servicio_al_cliente_ve_dni_enmascarado(http):
    sesion = _ingresar_empleado(http, "Servicio al Cliente", "EMP002").json()
    assert sesion["usuario"]["vista"] == "servicio-cliente"
    cabecera = {"Authorization": f"Bearer {sesion['access_token']}"}
    r = http.get("/api/v1/clientes", params={"texto": "Ramirez"}, headers=cabecera)
    assert r.status_code == 200
    assert r.json()["items"][0]["dni"] == "****5896"


def test_empleado_con_gerencia_equivocada(http):
    gerencias = {g["nombre"]: g["id_gerencia"] for g in http.get("/api/v1/catalogos/gerencias").json()}
    r = http.post(
        "/api/v1/auth/login-empleado",
        json={"id_gerencia": gerencias["Marketing"], "codigo_empleado": "EMP002", "password": PASSWORD_DEMO},
    )
    assert r.status_code == 401
