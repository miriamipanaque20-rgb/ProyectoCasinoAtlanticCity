from datetime import date
from typing import Any

import pyodbc

from aplicacion.nucleo.base_datos import ejecutar, ejecutar_uno


def obtener_saldo(conn: pyodbc.Connection, id_cliente: int) -> int:
    fila = ejecutar_uno(conn, "dbo.usp_Puntos_ObtenerSaldo", id_cliente=id_cliente)
    return int(fila["saldo"]) if fila else 0


def listar_movimientos(
    conn: pyodbc.Connection,
    id_cliente: int,
    *,
    desde: date | None = None,
    hasta: date | None = None,
    tipo: str | None = None,
    concepto: str | None = None,
    pagina: int = 1,
    tamano: int = 20,
) -> list[dict[str, Any]]:
    return ejecutar(
        conn,
        "dbo.usp_Puntos_ListarMovimientos",
        id_cliente=id_cliente,
        desde=desde,
        hasta=hasta,
        tipo=tipo,
        concepto=concepto,
        pagina=pagina,
        tamano=tamano,
    )


def ajustar(conn: pyodbc.Connection, id_cliente: int, puntos: int, motivo: str) -> int:
    fila = ejecutar_uno(conn, "dbo.usp_Puntos_Ajustar", id_cliente=id_cliente, puntos=puntos, motivo=motivo)
    assert fila is not None
    return int(fila["saldo"])
