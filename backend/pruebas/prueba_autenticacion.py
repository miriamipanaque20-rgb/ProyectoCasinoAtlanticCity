"""Ingreso de clientes y empleados: credenciales, mensajes de error genéricos y duración de la sesión."""

from datetime import UTC, datetime, timedelta

import bcrypt
import pytest

from aplicacion.nucleo import seguridad
from aplicacion.repositorios import autenticacion as repositorio_autenticacion

PASSWORD = "Demo2026!"
HASH = bcrypt.hashpw(PASSWORD.encode(), bcrypt.gensalt(rounds=4)).decode()
MENSAJE = "Correo, código o contraseña incorrectos"

CLIENTE = {
    "id_usuario": 2,
    "correo": "cliente1@atlanticcity.pe",
    "password_hash": HASH,
    "estado": "Activo",
    "rol": "Cliente",
    "id_cliente": 1,
    "nombres": "Carlos",
    "apellidos": "Ramirez Torres",
}
ADMIN = {
    **CLIENTE,
    "id_usuario": 1,
    "correo": "admin@atlanticcity.pe",
    "rol": "Administrador",
    "id_cliente": None,
    "nombres": None,
    "apellidos": None,
}
EMPLEADO_SC = {
    "id_usuario": 5,
    "correo": "empleado2@atlanticcity.pe",
    "password_hash": HASH,
    "estado": "Activo",
    "rol": "Empleado",
    "id_empleado": 2,
    "codigo_empleado": "EMP002",
    "nombres": "Lucia",
    "apellidos": "Castillo Vega",
    "cargo": "Atencion al cliente",
    "id_gerencia": 1,
    "gerencia": "Servicio al Cliente",
}


@pytest.fixture
def usuarios(monkeypatch):
    """Simula el repositorio con un diccionario de usuarios por correo y de empleados por (código, gerencia)."""
    por_correo: dict = {}
    por_codigo: dict = {}
    llamadas: list = []

    def por_correo_fn(_conn, correo):
        llamadas.append(correo)
        return por_correo.get(correo)

    monkeypatch.setattr(repositorio_autenticacion, "obtener_usuario_por_correo", por_correo_fn)
    monkeypatch.setattr(
        repositorio_autenticacion,
        "obtener_empleado_por_codigo",
        lambda _c, codigo, gerencia: por_codigo.get((codigo, gerencia)),
    )
    return por_correo, por_codigo, llamadas


def _login_cliente(cliente_api, correo, password=PASSWORD):
    return cliente_api.post("/api/v1/auth/login-cliente", json={"correo": correo, "password": password})


def _login_empleado(cliente_api, gerencia, codigo, password=PASSWORD):
    return cliente_api.post(
        "/api/v1/auth/login-empleado", json={"id_gerencia": gerencia, "codigo_empleado": codigo, "password": password}
    )


def test_cliente_con_credenciales_correctas(cliente_api, usuarios):
    usuarios[0]["cliente1@atlanticcity.pe"] = CLIENTE
    r = _login_cliente(cliente_api, "cliente1@atlanticcity.pe")
    assert r.status_code == 200
    cuerpo = r.json()
    assert cuerpo["usuario"]["vista"] == "cliente"
    assert cuerpo["usuario"]["nombre"] == "Carlos Ramirez Torres"
    datos = seguridad.decodificar_token(cuerpo["access_token"])
    assert datos["sub"] == "2" and datos["rol"] == "Cliente" and datos["id_cliente"] == 1


def test_administrador_ingresa_por_correo(cliente_api, usuarios):
    usuarios[0]["admin@atlanticcity.pe"] = ADMIN
    r = _login_cliente(cliente_api, "admin@atlanticcity.pe")
    assert r.status_code == 200
    assert r.json()["usuario"]["rol"] == "Administrador"
    assert r.json()["usuario"]["vista"] == "servicio-cliente"


def test_correo_con_mayusculas_y_espacios(cliente_api, usuarios):
    usuarios[0]["cliente1@atlanticcity.pe"] = CLIENTE
    r = _login_cliente(cliente_api, "  CLIENTE1@AtlanticCity.pe ")
    assert r.status_code == 200
    assert usuarios[2] == ["cliente1@atlanticcity.pe"]


def test_empleado_con_datos_correctos(cliente_api, usuarios):
    usuarios[1][("EMP002", 1)] = EMPLEADO_SC
    r = _login_empleado(cliente_api, 1, "EMP002")
    assert r.status_code == 200
    usuario = r.json()["usuario"]
    assert usuario["vista"] == "servicio-cliente" and usuario["gerencia"] == "Servicio al Cliente"


def test_empleado_de_operaciones_va_a_automatizacion(cliente_api, usuarios):
    operaciones = {**EMPLEADO_SC, "codigo_empleado": "EMP001", "id_gerencia": 3, "gerencia": "Operaciones"}
    usuarios[1][("EMP001", 3)] = operaciones
    r = _login_empleado(cliente_api, 3, "EMP001")
    assert r.status_code == 200
    assert r.json()["usuario"]["vista"] == "automatizacion"


def test_codigo_de_otra_gerencia_da_mensaje_generico(cliente_api, usuarios):
    usuarios[1][("EMP002", 1)] = EMPLEADO_SC
    r = _login_empleado(cliente_api, 3, "EMP002")
    assert r.status_code == 401 and r.json()["detail"] == MENSAJE


def test_contrasena_incorrecta_da_mensaje_generico(cliente_api, usuarios):
    usuarios[0]["cliente1@atlanticcity.pe"] = CLIENTE
    r = _login_cliente(cliente_api, "cliente1@atlanticcity.pe", "otraClave1")
    assert r.status_code == 401 and r.json()["detail"] == MENSAJE


def test_correo_inexistente_da_mensaje_generico(cliente_api, usuarios):
    r = _login_cliente(cliente_api, "nadie@atlanticcity.pe")
    assert r.status_code == 401 and r.json()["detail"] == MENSAJE


def test_usuario_inactivo_da_mensaje_generico(cliente_api, usuarios):
    usuarios[0]["cliente1@atlanticcity.pe"] = {**CLIENTE, "estado": "Inactivo"}
    r = _login_cliente(cliente_api, "cliente1@atlanticcity.pe")
    assert r.status_code == 401 and r.json()["detail"] == MENSAJE


def test_empleado_por_formulario_de_correo_da_mensaje_generico(cliente_api, usuarios):
    usuarios[0]["empleado2@atlanticcity.pe"] = {**EMPLEADO_SC, "id_cliente": None}
    r = _login_cliente(cliente_api, "empleado2@atlanticcity.pe")
    assert r.status_code == 401 and r.json()["detail"] == MENSAJE


def test_la_respuesta_no_incluye_la_contrasena_ni_el_hash(cliente_api, usuarios):
    usuarios[0]["cliente1@atlanticcity.pe"] = CLIENTE
    texto = _login_cliente(cliente_api, "cliente1@atlanticcity.pe").text
    assert HASH not in texto and "password" not in texto


def test_la_sesion_dura_60_minutos(cliente_api, usuarios):
    usuarios[0]["cliente1@atlanticcity.pe"] = CLIENTE
    token = _login_cliente(cliente_api, "cliente1@atlanticcity.pe").json()["access_token"]
    datos = seguridad.decodificar_token(token)
    duracion = datetime.fromtimestamp(datos["exp"], UTC) - datetime.fromtimestamp(datos["iat"], UTC)
    assert duracion == timedelta(minutes=60)


def test_hash_de_contrasena_es_bcrypt_y_verifica():
    h = seguridad.cifrar_contrasena("Clave2026")
    assert h.startswith("$2b$12$") and "Clave2026" not in h
    assert seguridad.verificar_contrasena("Clave2026", h)
    assert not seguridad.verificar_contrasena("otra", h)
