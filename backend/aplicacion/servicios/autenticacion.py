"""Ingreso dual al portal."""

import pyodbc

from aplicacion.esquemas.autenticacion import SesionSalida, UsuarioSesion
from aplicacion.nucleo import seguridad
from aplicacion.nucleo.errores import ErrorNegocio
from aplicacion.nucleo.sesion import (
    GERENCIA_DESARROLLO_NEGOCIOS,
    GERENCIA_MARKETING,
    GERENCIA_SERVICIO_CLIENTE,
    GERENCIAS_AUTOMATIZACION,
)
from aplicacion.repositorios import autenticacion as repo
from aplicacion.servicios import auditoria

MENSAJE_CREDENCIALES = "Correo, código o contraseña incorrectos"


def _credenciales_invalidas() -> ErrorNegocio:
    # Un único mensaje: no revela si el usuario existe, si está inactivo o si usó otra vía de ingreso
    return ErrorNegocio(0, MENSAJE_CREDENCIALES, 401)


def _emitir_sesion(usuario: UsuarioSesion) -> SesionSalida:
    datos = usuario.model_dump(exclude_none=True)
    datos["sub"] = str(datos.pop("id_usuario"))
    token, expira = seguridad.crear_token(datos)
    return SesionSalida(access_token=token, expira_en=expira, usuario=usuario)


def vista_para(rol: str, gerencia: str | None) -> str:
    if rol == "Cliente":
        return "cliente"
    if rol == "Administrador" or gerencia == GERENCIA_SERVICIO_CLIENTE:
        return "servicio-cliente"
    if gerencia == GERENCIA_MARKETING:
        return "marketing"
    if gerencia == GERENCIA_DESARROLLO_NEGOCIOS:
        return "desarrollo-negocios"
    if gerencia in GERENCIAS_AUTOMATIZACION:
        return "automatizacion"
    return "gerencia"


def _controlar_intento(conn: pyodbc.Connection, fila: dict | None, password_ok: bool, identificacion: str) -> None:
    """Bloqueo por intentos: 5 fallos seguidos bloquean 15 minutos.

    El hash se verifica siempre antes de llegar aquí, también con la cuenta bloqueada, para que el
    tiempo de respuesta no revele el bloqueo. El mensaje es siempre el genérico.
    """
    if not fila:
        raise _credenciales_invalidas()
    if fila.get("bloqueado"):
        raise _credenciales_invalidas()
    if not password_ok:
        resultado = repo.registrar_intento(conn, fila["id_usuario"], False)
        if resultado.get("bloqueada"):
            auditoria.registrar(
                conn,
                None,
                auditoria.BLOQUEO_POR_INTENTOS,
                "Usuario",
                fila["id_usuario"],
                f"5 intentos fallidos seguidos ({identificacion}); bloqueo de 15 minutos",
                actor="Sistema",
            )
        raise _credenciales_invalidas()
    repo.registrar_intento(conn, fila["id_usuario"], True)


def ingresar_cliente(conn: pyodbc.Connection, correo: str, password: str) -> SesionSalida:
    fila = repo.obtener_usuario_por_correo(conn, correo.strip().lower())
    password_ok = seguridad.verificar_contrasena(password, fila["password_hash"] if fila else None)
    if fila and fila["rol"] not in ("Cliente", "Administrador"):
        raise _credenciales_invalidas()  # vía de ingreso equivocada: no cuenta como intento
    _controlar_intento(conn, fila, password_ok, f"correo {correo.strip().lower()}")
    assert fila is not None
    if fila["estado"] != "Activo":
        raise _credenciales_invalidas()

    if fila["rol"] == "Cliente":
        nombre = f"{fila['nombres']} {fila['apellidos']}"
    else:
        nombre = "Administrador"
    usuario = UsuarioSesion(
        id_usuario=fila["id_usuario"],
        rol=fila["rol"],
        nombre=nombre,
        vista=vista_para(fila["rol"], None),
        id_cliente=fila["id_cliente"],
        cambio_obligatorio=bool(fila.get("debe_cambiar_password")),
        requiere_consentimiento=fila["rol"] == "Cliente" and fila.get("fecha_consentimiento") is None,
    )
    return _emitir_sesion(usuario)


def ingresar_empleado(conn: pyodbc.Connection, id_gerencia: int, codigo: str, password: str) -> SesionSalida:
    fila = repo.obtener_empleado_por_codigo(conn, codigo.strip(), id_gerencia)
    password_ok = seguridad.verificar_contrasena(password, fila["password_hash"] if fila else None)
    if fila and fila["rol"] != "Empleado":
        raise _credenciales_invalidas()
    _controlar_intento(conn, fila, password_ok, f"código {codigo.strip()}")
    assert fila is not None
    if fila["estado"] != "Activo":
        raise _credenciales_invalidas()

    usuario = UsuarioSesion(
        id_usuario=fila["id_usuario"],
        rol="Empleado",
        nombre=f"{fila['nombres']} {fila['apellidos']}",
        vista=vista_para("Empleado", fila["gerencia"]),
        id_empleado=fila["id_empleado"],
        id_gerencia=fila["id_gerencia"],
        gerencia=fila["gerencia"],
        cambio_obligatorio=bool(fila.get("debe_cambiar_password")),
    )
    return _emitir_sesion(usuario)
