"""Bloqueo por intentos fallidos, cambio obligatorio de contraseña, empleados, bitácora
de auditoría, consentimiento de datos personales y datos del cliente. Usa repositorios simulados."""

from datetime import date, datetime

import bcrypt
import pytest

from aplicacion.repositorios import auditoria as repositorio_auditoria
from aplicacion.repositorios import autenticacion as repositorio_autenticacion
from aplicacion.repositorios import clientes as repositorio_clientes
from aplicacion.repositorios import usuarios as repositorio_usuarios
from pruebas.utilidades import cabecera, error_sql

PASSWORD = "Demo2026!"
HASH = bcrypt.hashpw(PASSWORD.encode(), bcrypt.gensalt(rounds=4)).decode()
MENSAJE = "Correo, código o contraseña incorrectos"
CLIENTE = {
    "id_usuario": 2,
    "correo": "cliente1@atlanticcity.pe",
    "password_hash": HASH,
    "estado": "Activo",
    "bloqueado_hasta": None,
    "bloqueado": False,
    "debe_cambiar_password": False,
    "rol": "Cliente",
    "id_cliente": 1,
    "nombres": "Carlos",
    "apellidos": "Ramirez Torres",
    "fecha_consentimiento": datetime(2026, 1, 15),
}
PERFIL = {
    "id_cliente": 1,
    "dni": "74125896",
    "nombres": "Carlos",
    "apellidos": "Ramirez Torres",
    "telefono": "987654321",
    "correo": "cliente1@atlanticcity.pe",
    "fecha_registro": date(2026, 1, 15),
    "id_usuario": 2,
    "estado": "Activo",
    "segmento": "Oro",
    "saldo": 670,
    "id_referente": None,
    "dni_referente": None,
    "nombre_referente": None,
}


def _login(cliente_api, password=PASSWORD):
    return cliente_api.post(
        "/api/v1/auth/login-cliente", json={"correo": "cliente1@atlanticcity.pe", "password": password}
    )


@pytest.fixture
def intentos(monkeypatch):
    llamadas = []
    estado = {"usuario": dict(CLIENTE), "bloquea": False}

    def registrar(_c, id_usuario, exitoso):
        llamadas.append((id_usuario, exitoso))
        return {"bloqueada": estado["bloquea"] and not exitoso}

    monkeypatch.setattr(repositorio_autenticacion, "obtener_usuario_por_correo", lambda _c, _correo: estado["usuario"])
    monkeypatch.setattr(repositorio_autenticacion, "registrar_intento", registrar)
    return llamadas, estado


# ---------------------------------------------------------------- bloqueo por intentos
def test_intento_fallido_se_registra(cliente_api, intentos):
    llamadas, _ = intentos
    r = _login(cliente_api, "otraClave1")
    assert r.status_code == 401 and r.json()["detail"] == MENSAJE
    assert llamadas == [(2, False)]


def test_quinto_intento_bloquea_y_queda_en_la_bitacora(cliente_api, intentos):
    _, estado = intentos
    estado["bloquea"] = True
    r = _login(cliente_api, "otraClave1")
    assert r.status_code == 401 and r.json()["detail"] == MENSAJE
    assert cliente_api.auditoria[-1]["accion"] == "Bloqueo por intentos fallidos"
    assert cliente_api.auditoria[-1]["id_usuario"] is None  # lo registra el sistema


def test_cuenta_bloqueada_rechaza_la_contrasena_correcta_sin_contar(cliente_api, intentos):
    llamadas, estado = intentos
    estado["usuario"] = {**CLIENTE, "bloqueado": True}
    r = _login(cliente_api)
    assert r.status_code == 401 and r.json()["detail"] == MENSAJE
    assert llamadas == []


def test_ingreso_exitoso_reinicia_intentos_e_informa_flags(cliente_api, intentos):
    llamadas, estado = intentos
    estado["usuario"] = {**CLIENTE, "debe_cambiar_password": True, "fecha_consentimiento": None}
    r = _login(cliente_api)
    assert r.status_code == 200
    usuario = r.json()["usuario"]
    assert usuario["cambio_obligatorio"] is True and usuario["requiere_consentimiento"] is True
    assert llamadas == [(2, True)]


# ---------------------------------------------------------------- cambio y restablecimiento
@pytest.fixture
def credenciales(monkeypatch):
    cambios = []
    monkeypatch.setattr(
        repositorio_usuarios,
        "obtener_credencial",
        lambda _c, i: {"id_usuario": i, "password_hash": HASH, "estado": "Activo", "rol": "Cliente"},
    )
    monkeypatch.setattr(repositorio_usuarios, "actualizar_contrasena", lambda _c, i, h, d: cambios.append((i, h, d)))
    return cambios


def test_cambio_de_la_propia_contrasena(cliente_api, credenciales):
    r = cliente_api.post(
        "/api/v1/auth/cambiar-contrasena",
        json={"actual": PASSWORD, "nueva": "NuevaClave9"},
        headers=cabecera("cliente"),
    )
    assert r.status_code == 204
    id_usuario, nuevo_hash, debe_cambiar = credenciales[0]
    assert id_usuario == 2 and debe_cambiar is False and bcrypt.checkpw(b"NuevaClave9", nuevo_hash.encode())
    assert cliente_api.auditoria[-1]["accion"] == "Cambio de contraseña"


@pytest.mark.parametrize(
    ("datos", "mensaje"),
    [
        ({"actual": "otraClave1", "nueva": "NuevaClave9"}, "La contraseña actual no es correcta"),
        ({"actual": PASSWORD, "nueva": PASSWORD}, "La contraseña nueva debe ser distinta de la actual"),
        ({"actual": PASSWORD, "nueva": "corta"}, "8 caracteres"),
    ],
)
def test_cambio_rechazado(cliente_api, credenciales, datos, mensaje):
    r = cliente_api.post("/api/v1/auth/cambiar-contrasena", json=datos, headers=cabecera("servicio"))
    assert r.status_code == 422 and mensaje in r.json()["detail"]
    assert credenciales == []


def test_cambio_requiere_sesion(cliente_api, credenciales):
    assert (
        cliente_api.post("/api/v1/auth/cambiar-contrasena", json={"actual": "a", "nueva": "NuevaClave9"}).status_code
        == 401
    )


def test_servicio_al_cliente_restablece_a_un_cliente(cliente_api, credenciales, monkeypatch):
    monkeypatch.setattr(repositorio_clientes, "obtener_perfil", lambda _c, _i: dict(PERFIL))
    r = cliente_api.post(
        "/api/v1/clientes/1/restablecer-contrasena", json={"password": "Temporal2026"}, headers=cabecera("servicio")
    )
    assert r.status_code == 204
    assert credenciales[0][0] == 2 and credenciales[0][2] is True  # debe cambiarla al ingresar
    entrada = cliente_api.auditoria[-1]
    assert entrada["accion"] == "Restablecimiento de contraseña" and "Temporal2026" not in str(entrada)


def test_marketing_no_restablece(cliente_api, credenciales):
    r = cliente_api.post(
        "/api/v1/clientes/1/restablecer-contrasena", json={"password": "Temporal2026"}, headers=cabecera("marketing")
    )
    assert r.status_code == 403


# ---------------------------------------------------------------- administración
@pytest.mark.parametrize("perfil", ["servicio", "marketing", "ti", "cliente"])
def test_solo_el_administrador_administra(cliente_api, perfil):
    h = cabecera(perfil)
    assert cliente_api.get("/api/v1/admin/empleados", headers=h).status_code == 403
    assert cliente_api.get("/api/v1/admin/auditoria", headers=h).status_code == 403
    assert (
        cliente_api.post("/api/v1/admin/usuarios/5/estado", json={"estado": "Inactivo"}, headers=h).status_code == 403
    )


def test_registro_de_empleado(cliente_api, monkeypatch):
    registros = []

    def registrar(_c, **datos):
        registros.append(datos)
        return {"id_empleado": 6, "codigo_empleado": "EMP006", "id_usuario": 9}

    monkeypatch.setattr(repositorio_usuarios, "registrar_empleado", registrar)
    r = cliente_api.post(
        "/api/v1/admin/empleados",
        json={
            "nombres": "Paula",
            "apellidos": "Nuevo",
            "cargo": "Analista",
            "id_gerencia": 2,
            "correo": "Paula@AtlanticCity.pe",
            "password": "Temporal2026",
        },
        headers=cabecera("admin"),
    )
    assert r.status_code == 201 and r.json()["codigo_empleado"] == "EMP006"
    assert registros[0]["correo"] == "paula@atlanticcity.pe" and registros[0]["password_hash"].startswith("$2")
    assert (
        cliente_api.auditoria[-1]["accion"] == "Registro de empleado"
        and cliente_api.auditoria[-1]["id_entidad"] == "EMP006"
    )


def test_empleado_con_correo_repetido(cliente_api, monkeypatch):
    def repetido(*_a, **_k):
        raise error_sql("Ese correo ya está registrado", 50102)

    monkeypatch.setattr(repositorio_usuarios, "registrar_empleado", repetido)
    datos = {
        "nombres": "X",
        "apellidos": "Y",
        "cargo": "Z",
        "id_gerencia": 2,
        "correo": "a@b.pe",
        "password": "Temporal2026",
    }
    assert cliente_api.post("/api/v1/admin/empleados", json=datos, headers=cabecera("admin")).status_code == 409


def test_bloquear_y_no_bloquearse(cliente_api, monkeypatch):
    def cambiar(_c, id_usuario, estado, id_admin):
        if id_usuario == id_admin:
            raise error_sql("No puedes bloquear tu propia cuenta", 50123)
        return {"id_usuario": id_usuario, "estado": estado, "rol": "Empleado"}

    monkeypatch.setattr(repositorio_usuarios, "cambiar_estado", cambiar)
    r = cliente_api.post("/api/v1/admin/usuarios/5/estado", json={"estado": "Inactivo"}, headers=cabecera("admin"))
    assert r.status_code == 200 and r.json()["estado"] == "Inactivo"
    assert cliente_api.auditoria[-1]["accion"] == "Bloqueo de acceso"
    r = cliente_api.post("/api/v1/admin/usuarios/1/estado", json={"estado": "Inactivo"}, headers=cabecera("admin"))
    assert r.status_code == 409 and r.json()["detail"] == "No puedes bloquear tu propia cuenta"


def test_usuario_bloqueado_pierde_la_sesion(cliente_api, monkeypatch):
    monkeypatch.setattr(
        repositorio_autenticacion,
        "obtener_estado_usuario",
        lambda _c, i: {"id_usuario": i, "estado": "Inactivo", "rol": "Empleado"},
    )
    assert cliente_api.get("/api/v1/marketing/resumen", headers=cabecera("marketing")).status_code == 401


def test_bitacora_para_el_administrador(cliente_api, monkeypatch):
    fila = {
        "id_auditoria": 1,
        "fecha": datetime(2026, 11, 19, 10),
        "id_usuario": 5,
        "actor": "Lucia Castillo (Servicio al Cliente)",
        "accion": "Exportación de clientes",
        "entidad": "Archivo",
        "id_entidad": "clientes.csv",
        "detalle": "DNI y teléfono enmascarados",
        "total": 1,
    }
    pedidos = []
    monkeypatch.setattr(repositorio_auditoria, "listar", lambda _c, *a: pedidos.append(a) or [dict(fila)])
    r = cliente_api.get(
        "/api/v1/admin/auditoria?accion=Exportación de clientes&desde=2026-11-01", headers=cabecera("admin")
    )
    assert r.status_code == 200 and r.json()["items"][0]["accion"] == "Exportación de clientes"
    assert pedidos[0][:3] == (date(2026, 11, 1), None, "Exportación de clientes")
    assert (
        "Exportación de clientes"
        in cliente_api.get("/api/v1/admin/auditoria/acciones", headers=cabecera("admin")).json()
    )


def test_la_bitacora_no_detiene_la_accion(cliente_api, monkeypatch, credenciales):
    def falla(_c, **_d):
        raise RuntimeError("base caída")

    monkeypatch.setattr(repositorio_auditoria, "registrar", falla)
    r = cliente_api.post(
        "/api/v1/auth/cambiar-contrasena",
        json={"actual": PASSWORD, "nueva": "NuevaClave9"},
        headers=cabecera("cliente"),
    )
    assert r.status_code == 204 and len(credenciales) == 1


# ---------------------------------------------------------------- datos del cliente y consentimiento
def test_cliente_actualiza_su_telefono_y_correo(cliente_api, monkeypatch):
    actualizaciones = []
    monkeypatch.setattr(repositorio_clientes, "obtener_perfil", lambda _c, _i: dict(PERFIL))
    monkeypatch.setattr(repositorio_clientes, "actualizar", lambda _c, i, **d: actualizaciones.append((i, d)))
    r = cliente_api.put(
        "/api/v1/mi/datos", json={"telefono": "999111222", "correo": "Nuevo@Correo.pe"}, headers=cabecera("cliente")
    )
    assert r.status_code == 200
    assert actualizaciones == [
        (1, {"nombres": "Carlos", "apellidos": "Ramirez Torres", "telefono": "999111222", "correo": "nuevo@correo.pe"})
    ]


def test_cliente_con_correo_de_otro(cliente_api, monkeypatch):
    monkeypatch.setattr(repositorio_clientes, "obtener_perfil", lambda _c, _i: dict(PERFIL))

    def repetido(*_a, **_k):
        raise error_sql("Ese correo ya está registrado", 50102)

    monkeypatch.setattr(repositorio_clientes, "actualizar", repetido)
    r = cliente_api.put(
        "/api/v1/mi/datos", json={"telefono": "999111222", "correo": "otro@correo.pe"}, headers=cabecera("cliente")
    )
    assert r.status_code == 409


def test_cliente_acepta_el_consentimiento(cliente_api, monkeypatch):
    aceptados = []
    monkeypatch.setattr(repositorio_clientes, "registrar_consentimiento", lambda _c, i: aceptados.append(i))
    assert cliente_api.post("/api/v1/mi/consentimiento", headers=cabecera("cliente")).status_code == 204
    assert aceptados == [1] and cliente_api.auditoria[-1]["accion"] == "Consentimiento de datos personales"


def test_alta_sin_consentimiento(cliente_api):
    datos = {
        "dni": "70000001",
        "nombres": "Ana",
        "apellidos": "Prueba",
        "telefono": "999000111",
        "correo": "ana@correo.pe",
        "password": "Clave2026",
    }
    r = cliente_api.post("/api/v1/clientes", json=datos, headers=cabecera("servicio"))
    assert r.status_code == 422
    assert r.json()["detail"] == "Falta el consentimiento del cliente para el tratamiento de sus datos"


def test_consulta_de_datos_completos_del_administrador_queda_registrada(cliente_api, monkeypatch):
    monkeypatch.setattr(repositorio_clientes, "obtener_perfil", lambda _c, _i: dict(PERFIL))
    cliente_api.get("/api/v1/clientes/1", headers=cabecera("admin"))
    assert cliente_api.auditoria[-1]["accion"] == "Consulta de datos sensibles"
    assert "74125896" not in str(cliente_api.auditoria[-1])
    cliente_api.get("/api/v1/clientes/1", headers=cabecera("servicio"))
    assert len(cliente_api.auditoria) == 1  # Servicio al Cliente ve datos enmascarados: no se registra
