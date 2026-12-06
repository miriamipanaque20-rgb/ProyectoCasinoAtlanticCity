from typing import Any

import pyodbc

from aplicacion.nucleo.base_datos import ejecutar, ejecutar_uno


def registrar(conn: pyodbc.Connection, id_cliente: int, id_promocion: int) -> dict[str, Any]:
    fila = ejecutar_uno(conn, "dbo.usp_Canjes_Registrar", id_cliente=id_cliente, id_promocion=id_promocion)
    if fila is None:
        raise RuntimeError("usp_Canjes_Registrar no devolvió el canje")
    return fila


def listar_por_cliente(conn: pyodbc.Connection, id_cliente: int) -> list[dict[str, Any]]:
    return ejecutar(conn, "dbo.usp_Canjes_ListarPorCliente", id_cliente=id_cliente)


def consultar_codigo(conn: pyodbc.Connection, codigo: str) -> dict[str, Any]:
    fila = ejecutar_uno(conn, "dbo.usp_Canjes_ConsultarCodigo", codigo=codigo)
    if fila is None:
        raise RuntimeError("usp_Canjes_ConsultarCodigo no devolvió el código")
    return fila


def usar_codigo(conn: pyodbc.Connection, codigo: str, referencia: str) -> dict[str, Any]:
    fila = ejecutar_uno(conn, "dbo.usp_Canjes_UsarCodigo", codigo=codigo, referencia=referencia)
    if fila is None:
        raise RuntimeError("usp_Canjes_UsarCodigo no devolvió el código")
    return fila
