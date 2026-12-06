"""Automatización por archivos CSV. Operaciones, TI y Administrador."""

from datetime import date

import pyodbc
from fastapi import APIRouter, Depends, File, UploadFile
from fastapi.responses import Response

from aplicacion.esquemas.automatizacion import ResumenComprobantesSalida, ResumenImportacionSalida
from aplicacion.nucleo.base_datos import obtener_conexion
from aplicacion.rutas.dependencias import UsuarioActual, requiere_automatizacion
from aplicacion.servicios import auditoria
from aplicacion.servicios import automatizacion as servicio

router = APIRouter(prefix="/automatizacion", tags=["automatizacion"])


@router.post("/importaciones", response_model=ResumenImportacionSalida)
async def importar(
    archivo: UploadFile = File(...),
    usuario: UsuarioActual = Depends(requiere_automatizacion),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """Importa inscripciones y membresías: crea o actualiza clientes por DNI y resume las filas rechazadas."""
    # Se lee un byte más del límite para detectar archivos demasiado grandes sin cargarlos completos
    contenido = await archivo.read(servicio.TAMANO_MAXIMO + 1)
    resumen = servicio.importar(conn, archivo.filename, contenido)
    auditoria.registrar(
        conn,
        usuario,
        auditoria.IMPORTACION_CLIENTES,
        "Archivo",
        archivo.filename,
        f"{resumen['filas_leidas']} filas: {resumen['creados']} creados, {resumen['actualizados']} actualizados, "
        f"{resumen['rechazados']} rechazados",
    )
    return resumen


@router.post("/importaciones/comprobantes", response_model=ResumenComprobantesSalida)
async def importar_comprobantes(
    archivo: UploadFile = File(...),
    usuario: UsuarioActual = Depends(requiere_automatizacion),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """Importa comprobantes de consumo de la caja: cada fila abona sus puntos como el registro manual."""
    contenido = await archivo.read(servicio.TAMANO_MAXIMO + 1)
    resumen = servicio.importar_comprobantes(conn, archivo.filename, contenido)
    auditoria.registrar(
        conn,
        usuario,
        auditoria.IMPORTACION_COMPROBANTES,
        "Archivo",
        archivo.filename,
        f"{resumen['filas_leidas']} filas: {resumen['registrados']} registrados (+{resumen['puntos']} puntos), "
        f"{resumen['rechazados']} rechazados",
    )
    return resumen


def descarga_csv(contenido: bytes, nombre: str) -> Response:
    archivo = f"{nombre}_{date.today():%Y%m%d}.csv"
    return Response(
        content=contenido,
        media_type="text/csv; charset=utf-8",
        headers={"Content-Disposition": f'attachment; filename="{archivo}"'},
    )


@router.get("/exportaciones/clientes", response_class=Response)
def exportar_clientes(
    usuario: UsuarioActual = Depends(requiere_automatizacion), conn: pyodbc.Connection = Depends(obtener_conexion)
):
    """CSV de clientes con su segmento. DNI y teléfono enmascarados salvo para el Administrador."""
    contenido = servicio.exportar_clientes(conn, usuario)
    auditoria.registrar(
        conn,
        usuario,
        auditoria.EXPORTACION_CLIENTES,
        "Archivo",
        "clientes.csv",
        "DNI y teléfono completos" if usuario.es_admin else "DNI y teléfono enmascarados",
    )
    return descarga_csv(contenido, "clientes")


@router.get("/exportaciones/promociones", response_class=Response)
def exportar_promociones(
    _: UsuarioActual = Depends(requiere_automatizacion), conn: pyodbc.Connection = Depends(obtener_conexion)
):
    return descarga_csv(servicio.exportar_promociones(conn), "promociones")
