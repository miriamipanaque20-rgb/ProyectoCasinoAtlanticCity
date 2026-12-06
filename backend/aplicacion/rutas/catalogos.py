from typing import Any

import pyodbc
from fastapi import APIRouter, Depends

from aplicacion.nucleo.base_datos import obtener_conexion
from aplicacion.repositorios import catalogos as repo
from aplicacion.rutas.dependencias import UsuarioActual, obtener_usuario_actual

router = APIRouter(prefix="/catalogos", tags=["catálogos"])


@router.get("/gerencias")
def listar_gerencias(conn: pyodbc.Connection = Depends(obtener_conexion)) -> list[dict[str, Any]]:
    """Público: lo usa el formulario de ingreso de empleados."""
    return repo.listar_gerencias(conn)


@router.get("/categorias-caso")
def listar_categorias(
    _: UsuarioActual = Depends(obtener_usuario_actual), conn: pyodbc.Connection = Depends(obtener_conexion)
) -> list[dict[str, Any]]:
    return repo.listar_categorias_incidencia(conn)


@router.get("/juegos")
def listar_juegos(
    _: UsuarioActual = Depends(obtener_usuario_actual), conn: pyodbc.Connection = Depends(obtener_conexion)
) -> list[dict[str, Any]]:
    return repo.listar_juegos(conn)
