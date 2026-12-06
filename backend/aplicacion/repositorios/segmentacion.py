from typing import Any

import pyodbc

from aplicacion.nucleo.base_datos import ejecutar, ejecutar_uno


def recalcular(conn: pyodbc.Connection, origen: str, id_usuario: int | None) -> dict[str, Any]:
    fila = ejecutar_uno(conn, "dbo.usp_Segmentacion_Recalcular", origen=origen, id_usuario=id_usuario)
    if fila is None:
        raise RuntimeError("usp_Segmentacion_Recalcular no devolvió el resultado")
    return fila


def ultima_ejecucion(conn: pyodbc.Connection) -> dict[str, Any]:
    return ejecutar_uno(conn, "dbo.usp_Segmentacion_UltimaEjecucion") or {"automatica_hoy": False}


def resumen(conn: pyodbc.Connection) -> list[dict[str, Any]]:
    return ejecutar(conn, "dbo.usp_Segmentacion_Resumen")


def listar_clientes(
    conn: pyodbc.Connection, id_segmento: int | None, id_juego: int | None, pagina: int, tamano: int
) -> list[dict[str, Any]]:
    return ejecutar(
        conn,
        "dbo.usp_Segmentacion_ListarClientes",
        id_segmento=id_segmento,
        id_juego=id_juego,
        pagina=pagina,
        tamano=tamano,
    )


def resumen_marketing(conn: pyodbc.Connection) -> dict[str, Any]:
    return ejecutar_uno(conn, "dbo.usp_Marketing_Resumen") or {}
