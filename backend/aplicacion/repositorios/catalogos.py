from typing import Any

import pyodbc

from aplicacion.nucleo.base_datos import ejecutar


def listar_gerencias(conn: pyodbc.Connection) -> list[dict[str, Any]]:
    return ejecutar(conn, "dbo.usp_Catalogos_ListarGerencias")


def listar_categorias_incidencia(conn: pyodbc.Connection) -> list[dict[str, Any]]:
    return ejecutar(conn, "dbo.usp_Catalogos_ListarCategoriasIncidencia")


def listar_juegos(conn: pyodbc.Connection) -> list[dict[str, Any]]:
    return ejecutar(conn, "dbo.usp_Catalogos_ListarJuegos")
