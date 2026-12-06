"""Sesión y permisos por perfil (Anexo 6.6)."""

import hmac

import pyodbc
from fastapi import Depends, Header
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from aplicacion.nucleo import seguridad
from aplicacion.nucleo.base_datos import obtener_conexion
from aplicacion.nucleo.configuracion import obtener_configuracion
from aplicacion.nucleo.errores import ErrorNegocio
from aplicacion.nucleo.sesion import UsuarioActual
from aplicacion.repositorios import autenticacion as repositorio_autenticacion

__all__ = [
    "UsuarioActual",
    "obtener_usuario_actual",
    "requiere_admin",
    "requiere_automatizacion",
    "requiere_cliente",
    "requiere_marketing",
    "requiere_reportes",
    "requiere_servicio_cliente",
    "requiere_sistema_externo",
]

_bearer = HTTPBearer(auto_error=False)


def _no_autenticado(mensaje: str) -> ErrorNegocio:
    return ErrorNegocio(0, mensaje, 401)


def _sin_permiso() -> ErrorNegocio:
    return ErrorNegocio(0, "No tiene permisos para esta operación", 403)


def obtener_usuario_actual(
    credenciales: HTTPAuthorizationCredentials | None = Depends(_bearer),
    conn: pyodbc.Connection = Depends(obtener_conexion),
) -> UsuarioActual:
    if credenciales is None:
        raise _no_autenticado("Debe iniciar sesión")
    try:
        datos = seguridad.decodificar_token(credenciales.credentials)
    except seguridad.TokenExpirado as exc:
        raise _no_autenticado("La sesión expiró. Vuelva a ingresar") from exc
    except seguridad.TokenInvalido as exc:
        raise _no_autenticado("Debe iniciar sesión") from exc

    id_usuario = int(datos["sub"])
    # Se verifica en cada petición: un usuario que pasó a Inactivo pierde el acceso de inmediato
    estado = repositorio_autenticacion.obtener_estado_usuario(conn, id_usuario)
    if not estado or estado["estado"] != "Activo" or estado["rol"] != datos.get("rol"):
        raise _no_autenticado("Debe iniciar sesión")

    return UsuarioActual(
        id_usuario=id_usuario,
        rol=datos["rol"],
        id_cliente=datos.get("id_cliente"),
        id_empleado=datos.get("id_empleado"),
        gerencia=datos.get("gerencia"),
        nombre=datos.get("nombre"),
    )


def requiere_cliente(usuario: UsuarioActual = Depends(obtener_usuario_actual)) -> UsuarioActual:
    if usuario.rol != "Cliente" or usuario.id_cliente is None:
        raise _sin_permiso()
    return usuario


def requiere_servicio_cliente(usuario: UsuarioActual = Depends(obtener_usuario_actual)) -> UsuarioActual:
    """Gerencia de Servicio al Cliente o Administrador."""
    if not usuario.es_servicio_cliente:
        raise _sin_permiso()
    return usuario


def requiere_marketing(usuario: UsuarioActual = Depends(obtener_usuario_actual)) -> UsuarioActual:
    """Gerencia de Marketing o Administrador."""
    if not usuario.es_marketing:
        raise _sin_permiso()
    return usuario


def requiere_reportes(usuario: UsuarioActual = Depends(obtener_usuario_actual)) -> UsuarioActual:
    """Desarrollo de Negocios, Marketing o Administrador."""
    if not usuario.es_reportes:
        raise _sin_permiso()
    return usuario


def requiere_automatizacion(usuario: UsuarioActual = Depends(obtener_usuario_actual)) -> UsuarioActual:
    """Operaciones, TI o Administrador."""
    if not usuario.es_automatizacion:
        raise _sin_permiso()
    return usuario


def requiere_admin(usuario: UsuarioActual = Depends(obtener_usuario_actual)) -> UsuarioActual:
    if not usuario.es_admin:
        raise _sin_permiso()
    return usuario


def requiere_sistema_externo(x_api_key: str | None = Header(None, alias="X-API-Key")) -> None:
    """Sistemas externos (caja): clave en la cabecera X-API-Key, comparada en tiempo constante.

    Sin CLAVE_API_EXTERNA configurada, la integración está desactivada. La clave se valida antes de
    tocar la base, así que una clave inválida no revela si un código existe.
    """
    clave = obtener_configuracion().CLAVE_API_EXTERNA
    if not clave:
        raise ErrorNegocio(0, "La integración externa está desactivada", 503)
    if not x_api_key or not hmac.compare_digest(x_api_key.encode("utf-8"), clave.encode("utf-8")):
        raise ErrorNegocio(0, "Clave de integración inválida", 401)
