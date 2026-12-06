from typing import Any

import pyodbc

from aplicacion.nucleo.base_datos import ejecutar, ejecutar_uno


def obtener_credencial(conn: pyodbc.Connection, id_usuario: int) -> dict[str, Any] | None:
    return ejecutar_uno(conn, "dbo.usp_Usuarios_ObtenerCredencial", id_usuario=id_usuario)


def actualizar_contrasena(conn: pyodbc.Connection, id_usuario: int, password_hash: str, debe_cambiar: bool) -> None:
    ejecutar(
        conn,
        "dbo.usp_Usuarios_CambiarPassword",
        id_usuario=id_usuario,
        password_hash=password_hash,
        debe_cambiar=debe_cambiar,
    )


def cambiar_estado(conn: pyodbc.Connection, id_usuario: int, estado: str, id_admin: int) -> dict[str, Any]:
    fila = ejecutar_uno(conn, "dbo.usp_Usuarios_CambiarEstado", id_usuario=id_usuario, estado=estado, id_admin=id_admin)
    assert fila is not None
    return fila


def listar_empleados(
    conn: pyodbc.Connection, id_gerencia: int | None, texto: str | None, pagina: int, tamano: int
) -> list[dict[str, Any]]:
    return ejecutar(
        conn, "dbo.usp_Empleados_Listar", id_gerencia=id_gerencia, texto=texto, pagina=pagina, tamano=tamano
    )


def registrar_empleado(conn: pyodbc.Connection, **datos: Any) -> dict[str, Any]:
    fila = ejecutar_uno(conn, "dbo.usp_Empleados_Registrar", **datos)
    assert fila is not None
    return fila
