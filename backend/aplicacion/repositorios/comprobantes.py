from datetime import date
from decimal import Decimal
from typing import Any

import pyodbc

from aplicacion.nucleo.base_datos import ejecutar, ejecutar_uno


def registrar(
    conn: pyodbc.Connection, id_cliente: int, *, tipo: str, numero: str, fecha_emision: date, total: Decimal
) -> dict[str, Any]:
    fila = ejecutar_uno(
        conn,
        "dbo.usp_Comprobantes_Registrar",
        id_cliente=id_cliente,
        tipo=tipo,
        numero=numero,
        fecha_emision=fecha_emision,
        total=total,
    )
    assert fila is not None
    return fila


def listar_por_cliente(conn: pyodbc.Connection, id_cliente: int) -> list[dict[str, Any]]:
    return ejecutar(conn, "dbo.usp_Comprobantes_ListarPorCliente", id_cliente=id_cliente)


def anular(
    conn: pyodbc.Connection, id_cliente: int, id_comprobante: int, motivo: str, id_usuario: int | None
) -> dict[str, Any]:
    fila = ejecutar_uno(
        conn,
        "dbo.usp_Comprobantes_Anular",
        id_cliente=id_cliente,
        id_comprobante=id_comprobante,
        motivo=motivo,
        id_usuario=id_usuario,
    )
    assert fila is not None
    return fila


def registrar_por_dni(conn: pyodbc.Connection, datos: Any) -> dict[str, Any]:
    """Comprobante de la importación o de la caja: `datos` tiene dni, tipo, numero, fecha_emision y total."""
    fila = ejecutar_uno(
        conn,
        "dbo.usp_Comprobantes_RegistrarPorDni",
        dni=datos.dni,
        tipo=datos.tipo,
        numero=datos.numero,
        fecha_emision=datos.fecha_emision,
        total=datos.total,
    )
    assert fila is not None
    return fila
