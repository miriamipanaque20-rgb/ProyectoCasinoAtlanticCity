"""Recorrido de cuentas y seguridad contra la base real (LocalDB con los datos demo).

ESCRIBE en la base de desarrollo: crea un cliente y un empleado con datos aleatorios para poder repetirse.
Para volver a los datos demo limpios: .\\database\\desplegar_local.ps1 -Recrear
Se omite si la base no está disponible.
"""

import random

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


def _token(respuesta) -> dict[str, str]:
    assert respuesta.status_code == 200, respuesta.text
    return {"Authorization": f"Bearer {respuesta.json()['access_token']}"}


def test_cuentas_y_seguridad_contra_la_base():
    with TestClient(app) as http:
        gerencias = {g["nombre"]: g["id_gerencia"] for g in http.get("/api/v1/catalogos/gerencias").json()}

        def ingresar_cliente(correo, password):
            return http.post("/api/v1/auth/login-cliente", json={"correo": correo, "password": password})

        def ingresar_empleado(gerencia, codigo, password):
            return http.post(
                "/api/v1/auth/login-empleado",
                json={"id_gerencia": gerencias[gerencia], "codigo_empleado": codigo, "password": password},
            )

        sc = _token(ingresar_empleado("Servicio al Cliente", "EMP002", DEMO))
        admin = _token(ingresar_cliente("admin@atlanticcity.pe", DEMO))

        # Cliente nuevo con consentimiento
        sufijo = random.randint(1_000_000, 9_999_999)
        correo = f"cuentas{sufijo}@correo.pe"
        r = http.post(
            "/api/v1/clientes",
            headers=sc,
            json={
                "dni": f"6{sufijo}",
                "nombres": "Cuentas",
                "apellidos": "Integracion",
                "telefono": "999000000",
                "correo": correo,
                "password": "Inicial2026",
                "consentimiento": True,
            },
        )
        assert r.status_code == 201, r.text
        id_cliente = r.json()["id_cliente"]
        sesion = ingresar_cliente(correo, "Inicial2026").json()["usuario"]
        assert sesion["requiere_consentimiento"] is False and sesion["cambio_obligatorio"] is False

        # 5 intentos fallidos bloquean; la contraseña correcta no entra durante el bloqueo
        for _ in range(5):
            assert ingresar_cliente(correo, "Equivocada1").status_code == 401
        assert ingresar_cliente(correo, "Inicial2026").status_code == 401

        # Servicio al Cliente restablece (también desbloquea) y obliga a cambiarla
        r = http.post(
            f"/api/v1/clientes/{id_cliente}/restablecer-contrasena", json={"password": "Temporal2026"}, headers=sc
        )
        assert r.status_code == 204
        r = ingresar_cliente(correo, "Temporal2026")
        assert r.status_code == 200 and r.json()["usuario"]["cambio_obligatorio"] is True
        cliente = _token(r)
        r = http.post(
            "/api/v1/auth/cambiar-contrasena", json={"actual": "Temporal2026", "nueva": "Propia2026"}, headers=cliente
        )
        assert r.status_code == 204
        assert ingresar_cliente(correo, "Propia2026").json()["usuario"]["cambio_obligatorio"] is False

        # El cliente cambia su teléfono
        r = http.put("/api/v1/mi/datos", json={"telefono": "999111333", "correo": correo}, headers=cliente)
        assert r.status_code == 200 and r.json()["telefono"] == "999111333"

        # El Administrador registra un empleado, que debe cambiar la contraseña, y luego lo bloquea
        r = http.post(
            "/api/v1/admin/empleados",
            headers=admin,
            json={
                "nombres": "Empleado",
                "apellidos": f"Integracion {sufijo}",
                "cargo": "Analista",
                "id_gerencia": gerencias["Marketing"],
                "correo": f"emp{sufijo}@atlanticcity.pe",
                "password": "Temporal2026",
            },
        )
        assert r.status_code == 201, r.text
        codigo, id_usuario_emp = r.json()["codigo_empleado"], r.json()["id_usuario"]
        r = ingresar_empleado("Marketing", codigo, "Temporal2026")
        assert r.status_code == 200 and r.json()["usuario"]["cambio_obligatorio"] is True
        r = http.post(f"/api/v1/admin/usuarios/{id_usuario_emp}/estado", json={"estado": "Inactivo"}, headers=admin)
        assert r.status_code == 200
        assert ingresar_empleado("Marketing", codigo, "Temporal2026").status_code == 401

        # La bitácora tiene las acciones
        acciones = {a["accion"] for a in http.get("/api/v1/admin/auditoria?tamano=100", headers=admin).json()["items"]}
        for esperada in (
            "Registro de cliente",
            "Bloqueo por intentos fallidos",
            "Restablecimiento de contraseña",
            "Cambio de contraseña",
            "Registro de empleado",
            "Bloqueo de acceso",
        ):
            assert esperada in acciones, esperada
