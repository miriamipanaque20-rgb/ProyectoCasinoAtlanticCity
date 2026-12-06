from typing import Any

import pyodbc

from aplicacion.nucleo.base_datos import ejecutar


def exportar_clientes(conn: pyodbc.Connection) -> list[dict[str, Any]]:
    return ejecutar(conn, "dbo.usp_Exportacion_Clientes")


def exportar_promociones(conn: pyodbc.Connection) -> list[dict[str, Any]]:
    return ejecutar(conn, "dbo.usp_Exportacion_Promociones")
