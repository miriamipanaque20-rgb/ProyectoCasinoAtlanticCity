import json
from typing import Any

import pyodbc

from aplicacion.nucleo.base_datos import ejecutar, ejecutar_uno


def listar(conn: pyodbc.Connection, id_usuario: int, pagina: int, tamano: int) -> list[dict[str, Any]]:
    return ejecutar(
        conn, "dbo.usp_Notificaciones_ListarPorUsuario", id_usuario=id_usuario, pagina=pagina, tamano=tamano
    )


def contar_no_leidas(conn: pyodbc.Connection, id_usuario: int) -> int:
    fila = ejecutar_uno(conn, "dbo.usp_Notificaciones_ContarNoLeidas", id_usuario=id_usuario)
    return int(fila["no_leidas"]) if fila else 0


def marcar_leidas(conn: pyodbc.Connection, id_usuario: int, ids: list[int] | None) -> int:
    fila = ejecutar_uno(
        conn,
        "dbo.usp_Notificaciones_MarcarLeidas",
        id_usuario=id_usuario,
        ids=json.dumps(ids) if ids is not None else None,
    )
    return int(fila["marcadas"]) if fila else 0
