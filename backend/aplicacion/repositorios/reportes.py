from datetime import date
from typing import Any

import pyodbc

from aplicacion.nucleo.base_datos import ejecutar


def clientes_activos(
    conn: pyodbc.Connection,
    desde: date,
    hasta: date,
    id_segmento: int | None,
    id_juego: int | None,
    pagina: int,
    tamano: int,
) -> list[dict[str, Any]]:
    return ejecutar(
        conn,
        "dbo.usp_Reportes_ClientesActivos",
        desde=desde,
        hasta=hasta,
        id_segmento=id_segmento,
        id_juego=id_juego,
        pagina=pagina,
        tamano=tamano,
    )


def promociones(
    conn: pyodbc.Connection,
    desde: date,
    hasta: date,
    estado: str | None,
    id_segmento: int | None,
    pagina: int,
    tamano: int,
) -> list[dict[str, Any]]:
    return ejecutar(
        conn,
        "dbo.usp_Reportes_Promociones",
        desde=desde,
        hasta=hasta,
        estado=estado,
        id_segmento=id_segmento,
        pagina=pagina,
        tamano=tamano,
    )
