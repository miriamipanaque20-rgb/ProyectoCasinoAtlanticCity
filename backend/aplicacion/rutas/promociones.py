"""Gestión de promociones (Marketing y Administrador) y aprobación (solo Administrador)."""

import pyodbc
from fastapi import APIRouter, Depends, Query, status

from aplicacion.esquemas.comun import Pagina
from aplicacion.esquemas.promociones import (
    AprobacionSalida,
    DevolucionEntrada,
    EstadoPromocion,
    PromocionDetalleSalida,
    PromocionEntrada,
    PromocionGestionSalida,
    SuspensionEntrada,
)
from aplicacion.nucleo.base_datos import obtener_conexion
from aplicacion.rutas.dependencias import UsuarioActual, requiere_admin, requiere_marketing
from aplicacion.servicios import auditoria
from aplicacion.servicios import promociones as servicio

router = APIRouter(prefix="/promociones", tags=["promociones"])


@router.get("", response_model=Pagina[PromocionGestionSalida])
def listar(
    estado: EstadoPromocion | None = None,
    pagina: int = Query(1, ge=1),
    tamano: int = Query(20, ge=1, le=100),
    _: UsuarioActual = Depends(requiere_marketing),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    return servicio.listar(conn, estado, pagina, tamano)


@router.post("", response_model=PromocionDetalleSalida, status_code=status.HTTP_201_CREATED)
def crear(
    datos: PromocionEntrada,
    usuario: UsuarioActual = Depends(requiere_marketing),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """Crea la promoción en Borrador; queda pendiente de aprobación del Administrador."""
    return servicio.crear(conn, usuario, datos)


@router.get("/{id_promocion}", response_model=PromocionDetalleSalida)
def obtener(
    id_promocion: int,
    _: UsuarioActual = Depends(requiere_marketing),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    return servicio.obtener(conn, id_promocion)


@router.put("/{id_promocion}", response_model=PromocionDetalleSalida)
def actualizar(
    id_promocion: int,
    datos: PromocionEntrada,
    _: UsuarioActual = Depends(requiere_marketing),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """Solo en Borrador."""
    return servicio.actualizar(conn, id_promocion, datos)


@router.post("/{id_promocion}/aprobar", response_model=AprobacionSalida)
def aprobar(
    id_promocion: int,
    usuario: UsuarioActual = Depends(requiere_admin),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """Solo el Administrador. Si hoy está dentro de sus fechas, se activa y se avisa a los clientes."""
    resultado = servicio.aprobar(conn, usuario, id_promocion)
    auditoria.registrar(
        conn, usuario, auditoria.APROBACION_PROMOCION, "Promoción", id_promocion, f"Queda {resultado['estado']}"
    )
    return resultado


@router.post("/{id_promocion}/devolver", response_model=PromocionDetalleSalida)
def devolver(
    id_promocion: int,
    datos: DevolucionEntrada,
    usuario: UsuarioActual = Depends(requiere_admin),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """Solo el Administrador. La observación es obligatoria y queda visible para Marketing."""
    resultado = servicio.devolver(conn, usuario, id_promocion, datos.observacion)
    auditoria.registrar(
        conn, usuario, auditoria.DEVOLUCION_PROMOCION, "Promoción", id_promocion, datos.observacion[:300]
    )
    return resultado


@router.post("/{id_promocion}/suspender", response_model=AprobacionSalida)
def suspender(
    id_promocion: int,
    datos: SuspensionEntrada,
    usuario: UsuarioActual = Depends(requiere_marketing),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """Marketing o el Administrador. Deja de mostrarse y de canjearse; los códigos emitidos siguen sirviendo."""
    resultado = servicio.suspender(conn, usuario, id_promocion, datos.motivo)
    auditoria.registrar(conn, usuario, auditoria.SUSPENSION_PROMOCION, "Promoción", id_promocion, datos.motivo[:300])
    return resultado


@router.post("/{id_promocion}/reactivar", response_model=AprobacionSalida)
def reactivar(
    id_promocion: int,
    usuario: UsuarioActual = Depends(requiere_admin),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """Solo el Administrador. Vuelve a Activa si sigue en fechas (o Agotada si no tiene cupos)."""
    resultado = servicio.reactivar(conn, usuario, id_promocion)
    auditoria.registrar(
        conn, usuario, auditoria.REACTIVACION_PROMOCION, "Promoción", id_promocion, f"Queda {resultado['estado']}"
    )
    return resultado
