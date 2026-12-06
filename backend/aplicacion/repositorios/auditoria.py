from datetime import date
from typing import Any

import pyodbc

from aplicacion.nucleo.base_datos import ejecutar


def registrar(
    conn: pyodbc.Connection,
    *,
    id_usuario: int | None,
    actor: str,
    accion: str,
    entidad: str | None,
    id_entidad: str | None,
    detalle: str | None,
) -> None:
    ejecutar(
        conn,
        "dbo.usp_Auditoria_Registrar",
        id_usuario=id_usuario,
        actor=actor,
        accion=accion,
        entidad=entidad,
        id_entidad=id_entidad,
        detalle=detalle,
    )


def listar(
    conn: pyodbc.Connection,
    desde: date | None,
    hasta: date | None,
    accion: str | None,
    texto: str | None,
    pagina: int,
    tamano: int,
) -> list[dict[str, Any]]:
    return ejecutar(
        conn,
        "dbo.usp_Auditoria_Listar",
        desde=desde,
        hasta=hasta,
        accion=accion,
        texto=texto,
        pagina=pagina,
        tamano=tamano,
    )
