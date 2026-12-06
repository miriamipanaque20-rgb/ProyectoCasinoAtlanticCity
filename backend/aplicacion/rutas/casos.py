"""Atención de casos para Servicio al Cliente y el Administrador."""

import pyodbc
from fastapi import APIRouter, Depends, File, Form, Query, UploadFile, status

from aplicacion.esquemas.casos import (
    CambioEstadoEntrada,
    CasoDetalleSalida,
    CasoRegistradoSalida,
    CasoResumenSalida,
    ComentarioEntrada,
    EstadoCaso,
    ResumenServicioSalida,
    TipoCaso,
)
from aplicacion.esquemas.comun import Pagina
from aplicacion.nucleo.base_datos import obtener_conexion
from aplicacion.rutas.dependencias import UsuarioActual, requiere_servicio_cliente
from aplicacion.servicios import casos as servicio

router = APIRouter(prefix="/casos", tags=["casos"])


@router.post("", response_model=CasoRegistradoSalida, status_code=status.HTTP_201_CREATED)
async def registrar(
    id_cliente: int = Form(),
    tipo: TipoCaso = Form(),
    id_categoria: int = Form(),
    asunto: str = Form(min_length=1, max_length=150),
    descripcion: str = Form(min_length=1, max_length=500),
    archivos: list[UploadFile] | None = File(None),
    _: UsuarioActual = Depends(requiere_servicio_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """Registra un caso a nombre de un cliente (por ejemplo, en recepción)."""
    return await servicio.registrar(
        conn,
        id_cliente=id_cliente,
        tipo=tipo,
        id_categoria=id_categoria,
        asunto=asunto,
        descripcion=descripcion,
        adjuntos=archivos or [],
    )


@router.get("", response_model=Pagina[CasoResumenSalida])
def bandeja(
    estado: EstadoCaso | None = None,
    tipo: TipoCaso | None = None,
    id_categoria: int | None = None,
    texto: str | None = Query(None, max_length=100),
    pagina: int = Query(1, ge=1),
    tamano: int = Query(20, ge=1, le=100),
    _: UsuarioActual = Depends(requiere_servicio_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    return servicio.bandeja(
        conn, estado=estado, tipo=tipo, id_categoria=id_categoria, texto=texto, pagina=pagina, tamano=tamano
    )


@router.get("/resumen", response_model=ResumenServicioSalida)
def resumen(_: UsuarioActual = Depends(requiere_servicio_cliente), conn: pyodbc.Connection = Depends(obtener_conexion)):
    return servicio.resumen(conn)


@router.get("/{id_incidencia}", response_model=CasoDetalleSalida)
def detalle(
    id_incidencia: int,
    usuario: UsuarioActual = Depends(requiere_servicio_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    return servicio.detalle(conn, usuario, id_incidencia)


@router.patch("/{id_incidencia}/estado", response_model=CasoDetalleSalida)
def cambiar_estado(
    id_incidencia: int,
    datos: CambioEstadoEntrada,
    usuario: UsuarioActual = Depends(requiere_servicio_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    return servicio.cambiar_estado(
        conn, usuario, id_incidencia, estado=datos.estado, respuesta=datos.respuesta, comentario=datos.comentario
    )


@router.post("/{id_incidencia}/comentarios", response_model=CasoDetalleSalida)
def comentar(
    id_incidencia: int,
    datos: ComentarioEntrada,
    usuario: UsuarioActual = Depends(requiere_servicio_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """Comentario en un caso abierto, sin cambiar su estado. El cliente recibe un aviso."""
    return servicio.comentar_como_empleado(conn, usuario, id_incidencia, datos.comentario)
