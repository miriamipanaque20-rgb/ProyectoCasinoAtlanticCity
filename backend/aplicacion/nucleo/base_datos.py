"""Acceso a SQL Server. El backend SOLO ejecuta procedimientos almacenados."""

import re
from collections.abc import Iterator
from typing import Any

import pyodbc

from aplicacion.nucleo.configuracion import obtener_configuracion

_NOMBRE_SP = re.compile(r"^dbo\.usp_[A-Za-z]+_[A-Za-z]+$")
_NOMBRE_PARAM = re.compile(r"^[a-z_][a-z0-9_]*$")


def conectar() -> pyodbc.Connection:
    """Nueva conexión. autocommit=True porque cada procedimiento almacenado maneja su propia transacción."""
    return pyodbc.connect(obtener_configuracion().cadena_conexion, autocommit=True, timeout=10)


def obtener_conexion() -> Iterator[pyodbc.Connection]:
    """Dependencia de FastAPI: una conexión por petición."""
    conn = conectar()
    try:
        yield conn
    finally:
        conn.close()


def ejecutar(conn: pyodbc.Connection, procedimiento: str, **parametros: Any) -> list[dict[str, Any]]:
    """Ejecuta un procedimiento almacenado con parámetros nombrados y devuelve sus filas como dicts.

    Los nombres se validan con una lista blanca de formato; los valores van siempre como parámetros.
    """
    if not _NOMBRE_SP.match(procedimiento):
        raise ValueError(f"Nombre de procedimiento no permitido: {procedimiento}")
    for nombre in parametros:
        if not _NOMBRE_PARAM.match(nombre):
            raise ValueError(f"Nombre de parámetro no permitido: {nombre}")

    asignaciones = ", ".join(f"@{nombre} = ?" for nombre in parametros)
    sql = f"EXEC {procedimiento} {asignaciones}".rstrip()
    cursor = conn.cursor()
    try:
        cursor.execute(sql, *parametros.values())
        # Avanza hasta el primer conjunto de resultados (si lo hay)
        while cursor.description is None:
            if not cursor.nextset():
                return []
        columnas = [col[0] for col in cursor.description]
        return [dict(zip(columnas, fila, strict=True)) for fila in cursor.fetchall()]
    finally:
        cursor.close()


def ejecutar_uno(conn: pyodbc.Connection, procedimiento: str, **parametros: Any) -> dict[str, Any] | None:
    filas = ejecutar(conn, procedimiento, **parametros)
    return filas[0] if filas else None
