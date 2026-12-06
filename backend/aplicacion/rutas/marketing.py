"""Panel de Marketing: resumen y segmentación. Marketing y Administrador."""

import pyodbc
from fastapi import APIRouter, Depends, Query
from fastapi.encoders import jsonable_encoder
from fastapi.responses import JSONResponse

from aplicacion.esquemas.comun import Pagina
from aplicacion.esquemas.marketing import (
    ClienteSegmentoAdminSalida,
    RecalculoSalida,
    ResumenMarketingSalida,
    SegmentosSalida,
)
from aplicacion.nucleo.base_datos import obtener_conexion
from aplicacion.rutas.dependencias import UsuarioActual, requiere_marketing
from aplicacion.servicios import segmentacion as servicio

router = APIRouter(prefix="/marketing", tags=["marketing"])


@router.get("/resumen", response_model=ResumenMarketingSalida)
def resumen(_: UsuarioActual = Depends(requiere_marketing), conn: pyodbc.Connection = Depends(obtener_conexion)):
    return servicio.resumen_marketing(conn)


@router.get("/segmentos", response_model=SegmentosSalida)
def segmentos(_: UsuarioActual = Depends(requiere_marketing), conn: pyodbc.Connection = Depends(obtener_conexion)):
    return servicio.segmentos(conn)


@router.get(
    "/segmentos/clientes",
    responses={
        200: {"model": Pagina[ClienteSegmentoAdminSalida], "description": "gasto_90 solo para el Administrador"}
    },
)
def clientes_por_segmento(
    id_segmento: int | None = None,
    id_juego: int | None = None,
    pagina: int = Query(1, ge=1),
    tamano: int = Query(20, ge=1, le=100),
    usuario: UsuarioActual = Depends(requiere_marketing),
    conn: pyodbc.Connection = Depends(obtener_conexion),
) -> JSONResponse:
    resultado = servicio.listar_clientes(conn, usuario, id_segmento, id_juego, pagina, tamano)
    return JSONResponse(jsonable_encoder(resultado))


@router.post("/segmentos/recalcular", response_model=RecalculoSalida)
def recalcular(
    usuario: UsuarioActual = Depends(requiere_marketing), conn: pyodbc.Connection = Depends(obtener_conexion)
):
    """Recálculo a pedido (Anexo 6.1): queda registrado como manual con el usuario."""
    return servicio.recalcular(conn, usuario)
