"""Descarga protegida de adjuntos."""

import pyodbc
from fastapi import APIRouter, Depends
from fastapi.responses import FileResponse

from aplicacion.nucleo.base_datos import obtener_conexion
from aplicacion.rutas.dependencias import UsuarioActual, obtener_usuario_actual
from aplicacion.servicios import casos as servicio_casos

router = APIRouter(prefix="/adjuntos", tags=["adjuntos"])


@router.get("/{id_adjunto}", response_class=FileResponse)
def descargar(
    id_adjunto: int,
    usuario: UsuarioActual = Depends(obtener_usuario_actual),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """Solo el cliente dueño del caso, Servicio al Cliente o el Administrador. Para otros, no existe."""
    ruta, nombre, tipo_mime = servicio_casos.archivo_adjunto(conn, usuario, id_adjunto)
    return FileResponse(ruta, media_type=tipo_mime, filename=nombre)
