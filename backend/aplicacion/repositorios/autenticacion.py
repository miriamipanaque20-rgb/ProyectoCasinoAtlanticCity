from typing import Any

import pyodbc

from aplicacion.nucleo.base_datos import ejecutar_uno


def obtener_usuario_por_correo(conn: pyodbc.Connection, correo: str) -> dict[str, Any] | None:
    return ejecutar_uno(conn, "dbo.usp_Auth_ObtenerUsuarioPorCorreo", correo=correo)


def obtener_empleado_por_codigo(conn: pyodbc.Connection, codigo: str, id_gerencia: int) -> dict[str, Any] | None:
    return ejecutar_uno(conn, "dbo.usp_Auth_ObtenerEmpleadoPorCodigo", codigo_empleado=codigo, id_gerencia=id_gerencia)


def obtener_estado_usuario(conn: pyodbc.Connection, id_usuario: int) -> dict[str, Any] | None:
    return ejecutar_uno(conn, "dbo.usp_Auth_ObtenerEstadoUsuario", id_usuario=id_usuario)


def registrar_intento(conn: pyodbc.Connection, id_usuario: int, exitoso: bool) -> dict[str, Any]:
    """Suma un intento fallido (bloquea al quinto) o reinicia la cuenta tras un ingreso exitoso."""
    fila = ejecutar_uno(conn, "dbo.usp_Auth_RegistrarIntento", id_usuario=id_usuario, exitoso=exitoso)
    return fila or {"bloqueada": False}
