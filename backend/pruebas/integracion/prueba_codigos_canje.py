"""Recorrido del código de canje contra la base real (LocalDB con los datos demo).

ESCRIBE en la base de desarrollo: crea una promoción con código aleatorio para poder repetirse.
Para volver a los datos demo limpios: .\\database\\desplegar_local.ps1 -Recrear
Se omite si la base no está disponible.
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
CLAVE = "clave-de-integracion-para-pruebas"


def _token(respuesta) -> dict[str, str]:
    assert respuesta.status_code == 200, respuesta.text
    return {"Authorization": f"Bearer {respuesta.json()['access_token']}"}


def test_canje_codigo_y_uso_por_la_caja(monkeypatch):
    monkeypatch.setattr(obtener_configuracion(), "CLAVE_API_EXTERNA", CLAVE)
    caja = {"X-API-Key": CLAVE}
    with TestClient(app) as http:
        ids = {g["nombre"]: g["id_gerencia"] for g in http.get("/api/v1/catalogos/gerencias").json()}
        marketing = _token(
            http.post(
                "/api/v1/auth/login-empleado",
                json={"id_gerencia": ids["Marketing"], "codigo_empleado": "EMP003", "password": DEMO},
            )
        )
        admin = _token(
            http.post("/api/v1/auth/login-cliente", json={"correo": "admin@atlanticcity.pe", "password": DEMO})
        )
        carlos = _token(
            http.post("/api/v1/auth/login-cliente", json={"correo": "cliente1@atlanticcity.pe", "password": DEMO})
        )

        # Promoción para Oro (Carlos), 0 puntos, aprobada por el Administrador
        segmentos = {
            s["segmento"]: s["id_segmento"]
            for s in http.get("/api/v1/marketing/segmentos", headers=marketing).json()["segmentos"]
        }
        sufijo = random.randint(10_000, 99_999)
        hoy = date.today()
        r = http.post(
            "/api/v1/promociones",
            headers=marketing,
            json={
                "codigo": f"CC{sufijo}",
                "nombre": f"Codigo integracion {sufijo}",
                "descripcion": "Prueba del codigo de canje",
                "descuento": 15,
                "puntos_requeridos": 0,
                "cupos": 3,
                "fecha_inicio": hoy.isoformat(),
                "fecha_fin": (hoy + timedelta(days=7)).isoformat(),
                "segmentos": [segmentos["Oro"]],
            },
        )
        assert r.status_code == 201, r.text
        id_promocion = r.json()["id_promocion"]
        assert http.post(f"/api/v1/promociones/{id_promocion}/aprobar", headers=admin).json()["estado"] == "Activa"

        # Carlos canjea y recibe su código
        r = http.post(f"/api/v1/mi/promociones/{id_promocion}/canje", headers=carlos)
        assert r.status_code == 200, r.text
        codigo = r.json()["codigo"]
        assert codigo.startswith("AC-") and len(codigo) == 12 and r.json()["descuento"] == 15

        # Lo vuelve a consultar en "Mis códigos": Disponible
        mios = {c["codigo"]: c for c in http.get("/api/v1/mi/canjes", headers=carlos).json()}
        assert mios[codigo]["estado_codigo"] == "Disponible"

        # La caja lo consulta (en minúsculas y sin guiones) y lo usa
        r = http.get(f"/api/v1/externo/codigos/{codigo.replace('-', '').lower()}", headers=caja)
        assert r.status_code == 200 and r.json()["estado_codigo"] == "Disponible" and r.json()["dni"] == "****5896"
        r = http.post(f"/api/v1/externo/codigos/{codigo}/uso", json={"referencia": f"Ticket {sufijo}"}, headers=caja)
        assert r.status_code == 200 and r.json()["estado_codigo"] == "Usado"

        # Segundo uso rechazado; Carlos lo ve Usado
        r = http.post(f"/api/v1/externo/codigos/{codigo}/uso", json={"referencia": "Otro ticket"}, headers=caja)
        assert r.status_code == 409 and r.json()["detail"] == "Este código ya fue usado"
        mios = {c["codigo"]: c for c in http.get("/api/v1/mi/canjes", headers=carlos).json()}
        assert mios[codigo]["estado_codigo"] == "Usado" and mios[codigo]["fecha_uso"] is not None

        # Sin clave, la caja no puede consultar
        assert http.get(f"/api/v1/externo/codigos/{codigo}").status_code == 401
