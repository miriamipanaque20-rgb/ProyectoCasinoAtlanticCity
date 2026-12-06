"""Administración (solo el Administrador): empleados, bloqueo de accesos y bitácora."""

from datetime import date

import pyodbc
from fastapi import APIRouter, Depends, Query, status

from aplicacion.esquemas.comun import Pagina
from aplicacion.esquemas.cuentas import (
    AuditoriaSalida,
    ContrasenaTemporalEntrada,
    EmpleadoEntrada,
    EmpleadoRegistradoSalida,
    EmpleadoSalida,
    EstadoUsuarioEntrada,
    EstadoUsuarioSalida,
)
from aplicacion.nucleo.base_datos import obtener_conexion
from aplicacion.rutas.dependencias import UsuarioActual, requiere_admin
from aplicacion.servicios import auditoria
from aplicacion.servicios import cuentas as servicio_cuentas

router = APIRouter(prefix="/admin", tags=["administración"])


@router.get("/empleados", response_model=Pagina[EmpleadoSalida])
def empleados(
    id_gerencia: int | None = None,
    texto: str | None = Query(None, max_length=100),
    pagina: int = Query(1, ge=1),
    tamano: int = Query(20, ge=1, le=100),
    _: UsuarioActual = Depends(requiere_admin),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    return servicio_cuentas.listar_empleados(conn, id_gerencia, texto, pagina, tamano)


@router.post("/empleados", response_model=EmpleadoRegistradoSalida, status_code=status.HTTP_201_CREATED)
def registrar_empleado(
    datos: EmpleadoEntrada,
    usuario: UsuarioActual = Depends(requiere_admin),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """Registra un empleado con el siguiente código EMP###; debe cambiar la contraseña al ingresar."""
    return servicio_cuentas.registrar_empleado(conn, usuario, datos)


@router.post("/usuarios/{id_usuario}/estado", response_model=EstadoUsuarioSalida)
def cambiar_estado(
    id_usuario: int,
    datos: EstadoUsuarioEntrada,
    usuario: UsuarioActual = Depends(requiere_admin),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """Bloquea (Inactivo) o desbloquea (Activo) el acceso de un empleado o de un cliente."""
    return servicio_cuentas.cambiar_estado(conn, usuario, id_usuario, datos.estado)


@router.post("/usuarios/{id_usuario}/restablecer-contrasena", status_code=status.HTTP_204_NO_CONTENT)
def restablecer_contrasena(
    id_usuario: int,
    datos: ContrasenaTemporalEntrada,
    usuario: UsuarioActual = Depends(requiere_admin),
    conn: pyodbc.Connection = Depends(obtener_conexion),
) -> None:
    servicio_cuentas.restablecer_usuario(conn, usuario, id_usuario, datos.password)


@router.get("/auditoria/acciones", response_model=list[str])
def acciones_auditoria(_: UsuarioActual = Depends(requiere_admin)):
    """Valores del filtro de acción de la bitácora."""
    return auditoria.ACCIONES


@router.get("/auditoria", response_model=Pagina[AuditoriaSalida])
def bitacora(
    desde: date | None = None,
    hasta: date | None = None,
    accion: str | None = Query(None, max_length=60),
    texto: str | None = Query(None, max_length=100),
    pagina: int = Query(1, ge=1),
    tamano: int = Query(20, ge=1, le=100),
    _: UsuarioActual = Depends(requiere_admin),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    return servicio_cuentas.listar_auditoria(conn, desde, hasta, accion, texto, pagina, tamano)
