"""Gestión y aprobación de promociones."""

from typing import Any

import pyodbc

from aplicacion.esquemas.comun import Pagina
from aplicacion.esquemas.promociones import PromocionEntrada
from aplicacion.nucleo.errores import ErrorNegocio
from aplicacion.nucleo.sesion import UsuarioActual
from aplicacion.repositorios import promociones as repo
from aplicacion.servicios.paginacion import paginar


def listar(conn: pyodbc.Connection, estado: str | None, pagina: int, tamano: int) -> Pagina[dict]:
    return paginar(repo.listar(conn, estado, pagina, tamano), pagina, tamano)


def obtener(conn: pyodbc.Connection, id_promocion: int) -> dict[str, Any]:
    fila = repo.obtener(conn, id_promocion)
    if not fila:
        raise ErrorNegocio(50609, "Promoción no encontrada", 404)
    return fila


def crear(conn: pyodbc.Connection, usuario: UsuarioActual, datos: PromocionEntrada) -> dict[str, Any]:
    # El autor es el empleado de Marketing; si la crea el Administrador queda sin autor (no es empleado)
    id_promocion = repo.crear(conn, usuario.id_empleado, **datos.model_dump())
    return obtener(conn, id_promocion)


def actualizar(conn: pyodbc.Connection, id_promocion: int, datos: PromocionEntrada) -> dict[str, Any]:
    repo.actualizar(conn, id_promocion, **datos.model_dump())
    return obtener(conn, id_promocion)


def aprobar(conn: pyodbc.Connection, usuario: UsuarioActual, id_promocion: int) -> dict[str, Any]:
    return repo.aprobar(conn, id_promocion, usuario.id_usuario)


def devolver(conn: pyodbc.Connection, usuario: UsuarioActual, id_promocion: int, observacion: str) -> dict[str, Any]:
    repo.devolver(conn, id_promocion, usuario.id_usuario, observacion)
    return obtener(conn, id_promocion)


def suspender(conn: pyodbc.Connection, usuario: UsuarioActual, id_promocion: int, motivo: str) -> dict[str, Any]:
    return repo.suspender(conn, id_promocion, usuario.id_usuario, motivo)


def reactivar(conn: pyodbc.Connection, usuario: UsuarioActual, id_promocion: int) -> dict[str, Any]:
    return repo.reactivar(conn, id_promocion, usuario.id_usuario)
