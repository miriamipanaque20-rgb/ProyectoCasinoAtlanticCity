"""Reportes (RF05). Desarrollo de Negocios, Marketing y Administrador."""

from datetime import date

import pyodbc
from fastapi import APIRouter, Depends, Query
from fastapi.encoders import jsonable_encoder
from fastapi.responses import JSONResponse, Response

from aplicacion.esquemas.comun import Pagina
from aplicacion.esquemas.reportes import ClienteActivoAdminSalida, EstadoPromocion, PromocionReporteSalida
from aplicacion.nucleo.base_datos import obtener_conexion
from aplicacion.rutas.automatizacion import descarga_csv
from aplicacion.rutas.dependencias import UsuarioActual, requiere_reportes
from aplicacion.servicios import auditoria
from aplicacion.servicios import reportes as servicio

router = APIRouter(prefix="/reportes", tags=["reportes"])


@router.get(
    "/clientes-activos",
    responses={200: {"model": Pagina[ClienteActivoAdminSalida], "description": "gasto solo para el Administrador"}},
)
def clientes_activos(
    desde: date | None = None,
    hasta: date | None = None,
    id_segmento: int | None = None,
    id_juego: int | None = None,
    pagina: int = Query(1, ge=1),
    tamano: int = Query(20, ge=1, le=100),
    usuario: UsuarioActual = Depends(requiere_reportes),
    conn: pyodbc.Connection = Depends(obtener_conexion),
) -> JSONResponse:
    resultado = servicio.clientes_activos(conn, usuario, desde, hasta, id_segmento, id_juego, pagina, tamano)
    return JSONResponse(jsonable_encoder(resultado))


@router.get("/promociones", response_model=Pagina[PromocionReporteSalida])
def promociones(
    desde: date | None = None,
    hasta: date | None = None,
    estado: EstadoPromocion | None = None,
    id_segmento: int | None = None,
    pagina: int = Query(1, ge=1),
    tamano: int = Query(20, ge=1, le=100),
    _: UsuarioActual = Depends(requiere_reportes),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """Desempeño de promociones (RF05): canjes, puntos canjeados y uso de cupos."""
    return servicio.promociones(conn, desde, hasta, estado, id_segmento, pagina, tamano)


@router.get("/clientes-activos/csv", response_class=Response)
def clientes_activos_csv(
    desde: date | None = None,
    hasta: date | None = None,
    id_segmento: int | None = None,
    id_juego: int | None = None,
    usuario: UsuarioActual = Depends(requiere_reportes),
    conn: pyodbc.Connection = Depends(obtener_conexion),
) -> Response:
    """Mismo reporte en CSV, hasta 5,000 filas. La columna de gasto solo para el Administrador."""
    contenido = servicio.clientes_activos_csv(conn, usuario, desde, hasta, id_segmento, id_juego)
    auditoria.registrar(conn, usuario, auditoria.DESCARGA_REPORTE, "Reporte", "clientes-activos",
                        "Con gasto" if usuario.es_admin else "Sin gasto")  # fmt: skip
    return descarga_csv(contenido, "clientes_activos")


@router.get("/promociones/csv", response_class=Response)
def promociones_csv(
    desde: date | None = None,
    hasta: date | None = None,
    estado: EstadoPromocion | None = None,
    id_segmento: int | None = None,
    usuario: UsuarioActual = Depends(requiere_reportes),
    conn: pyodbc.Connection = Depends(obtener_conexion),
) -> Response:
    contenido = servicio.promociones_csv(conn, desde, hasta, estado, id_segmento)
    auditoria.registrar(conn, usuario, auditoria.DESCARGA_REPORTE, "Reporte", "promociones", None)
    return descarga_csv(contenido, "promociones")
