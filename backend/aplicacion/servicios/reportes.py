"""Reporte de clientes más activos (RF05)."""

from datetime import date, timedelta

import pyodbc

from aplicacion.esquemas.comun import Pagina
from aplicacion.esquemas.reportes import ClienteActivoAdminSalida, ClienteActivoSalida, PromocionReporteSalida
from aplicacion.nucleo.errores import ErrorNegocio
from aplicacion.nucleo.sesion import UsuarioActual
from aplicacion.repositorios import reportes as repo
from aplicacion.servicios.automatizacion import csv_seguro

DIAS_POR_DEFECTO = 90
DIAS_MAXIMOS = 366


def periodo(desde: date | None, hasta: date | None) -> tuple[date, date]:
    """Por defecto, los últimos 90 días hasta hoy. Valida el orden y el máximo de 366 días."""
    hasta = hasta or date.today()
    desde = desde or hasta - timedelta(days=DIAS_POR_DEFECTO)
    if desde > hasta:
        raise ErrorNegocio(0, "La fecha inicial no puede ser posterior a la final", 422)
    if (hasta - desde).days + 1 > DIAS_MAXIMOS:
        raise ErrorNegocio(0, "El periodo no puede superar 366 días", 422)
    return desde, hasta


def clientes_activos(
    conn: pyodbc.Connection,
    usuario: UsuarioActual,
    desde: date | None,
    hasta: date | None,
    id_segmento: int | None,
    id_juego: int | None,
    pagina: int,
    tamano: int,
) -> Pagina[ClienteActivoSalida] | Pagina[ClienteActivoAdminSalida]:
    """El gasto (dato financiero) solo llega al Administrador: los demás usan un schema sin ese campo."""
    inicio, fin = periodo(desde, hasta)
    filas = repo.clientes_activos(conn, inicio, fin, id_segmento, id_juego, pagina, tamano)
    total = filas[0]["total"] if filas else 0
    if usuario.es_admin:
        items_admin = [ClienteActivoAdminSalida.model_validate(f) for f in filas]
        return Pagina[ClienteActivoAdminSalida](items=items_admin, total=total, pagina=pagina, tamano=tamano)
    items = [ClienteActivoSalida.model_validate(f) for f in filas]
    return Pagina[ClienteActivoSalida](items=items, total=total, pagina=pagina, tamano=tamano)


def promociones(
    conn: pyodbc.Connection,
    desde: date | None,
    hasta: date | None,
    estado: str | None,
    id_segmento: int | None,
    pagina: int,
    tamano: int,
) -> Pagina[PromocionReporteSalida]:
    """Desempeño de promociones: canjes y puntos del periodo y uso total de cupos."""
    inicio, fin = periodo(desde, hasta)
    filas = repo.promociones(conn, inicio, fin, estado, id_segmento, pagina, tamano)
    total = filas[0]["total"] if filas else 0
    items = [PromocionReporteSalida.model_validate(f) for f in filas]
    return Pagina[PromocionReporteSalida](items=items, total=total, pagina=pagina, tamano=tamano)


# ---------------------------------------------------------------- descarga CSV
FILAS_CSV = 5000
COLUMNAS_CLIENTES_CSV = ("posicion", "nombres", "apellidos", "segmento", "visitas", "puntos", "juego")
COLUMNAS_PROMOCIONES_CSV = (
    "codigo", "nombre", "estado", "fecha_inicio", "fecha_fin", "puntos_requeridos", "cupos", "segmentos",
    "canjes_periodo", "puntos_canjeados", "cupos_usados", "porcentaje_uso",
)  # fmt: skip


def clientes_activos_csv(
    conn: pyodbc.Connection,
    usuario: UsuarioActual,
    desde: date | None,
    hasta: date | None,
    id_segmento: int | None,
    id_juego: int | None,
) -> bytes:
    """Todas las filas del reporte (hasta 5,000). El gasto solo sale en el CSV del Administrador."""
    pagina = clientes_activos(conn, usuario, desde, hasta, id_segmento, id_juego, 1, FILAS_CSV)
    columnas = COLUMNAS_CLIENTES_CSV + (("gasto",) if usuario.es_admin else ())
    return csv_seguro(columnas, (f.model_dump() for f in pagina.items))


def promociones_csv(
    conn: pyodbc.Connection, desde: date | None, hasta: date | None, estado: str | None, id_segmento: int | None
) -> bytes:
    pagina = promociones(conn, desde, hasta, estado, id_segmento, 1, FILAS_CSV)
    return csv_seguro(COLUMNAS_PROMOCIONES_CSV, (f.model_dump() for f in pagina.items))
