"""Segmentación de clientes y resumen de Marketing."""

from typing import Any

import pyodbc

from aplicacion.esquemas.comun import Pagina
from aplicacion.esquemas.marketing import ClienteSegmentoAdminSalida, ClienteSegmentoSalida
from aplicacion.nucleo.sesion import UsuarioActual
from aplicacion.repositorios import segmentacion as repo


def _ultima(conn: pyodbc.Connection) -> dict[str, Any] | None:
    fila = repo.ultima_ejecucion(conn)
    return {k: v for k, v in fila.items() if k != "automatica_hoy"} if fila.get("id_ejecucion") else None


def segmentos(conn: pyodbc.Connection) -> dict[str, Any]:
    return {"segmentos": repo.resumen(conn), "ultima_ejecucion": _ultima(conn)}


def resumen_marketing(conn: pyodbc.Connection) -> dict[str, Any]:
    indicadores = repo.resumen_marketing(conn)
    return {**indicadores, "segmentos": repo.resumen(conn), "ultima_ejecucion": _ultima(conn)}


def listar_clientes(
    conn: pyodbc.Connection,
    usuario: UsuarioActual,
    id_segmento: int | None,
    id_juego: int | None,
    pagina: int,
    tamano: int,
) -> Pagina[ClienteSegmentoSalida] | Pagina[ClienteSegmentoAdminSalida]:
    """El gasto (dato financiero) solo llega al Administrador: Marketing usa un schema sin ese campo."""
    filas = repo.listar_clientes(conn, id_segmento, id_juego, pagina, tamano)
    total = filas[0]["total"] if filas else 0
    if usuario.es_admin:
        items_admin = [ClienteSegmentoAdminSalida.model_validate(f) for f in filas]
        return Pagina[ClienteSegmentoAdminSalida](items=items_admin, total=total, pagina=pagina, tamano=tamano)
    items = [ClienteSegmentoSalida.model_validate(f) for f in filas]
    return Pagina[ClienteSegmentoSalida](items=items, total=total, pagina=pagina, tamano=tamano)


def recalcular(conn: pyodbc.Connection, usuario: UsuarioActual) -> dict[str, Any]:
    return repo.recalcular(conn, "Manual", usuario.id_usuario)
