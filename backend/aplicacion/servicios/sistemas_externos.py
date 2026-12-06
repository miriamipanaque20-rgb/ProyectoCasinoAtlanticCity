"""Validación y uso de códigos de canje por un sistema externo."""

import re
from typing import Any

import pyodbc

from aplicacion.nucleo.errores import ErrorNegocio
from aplicacion.repositorios import canjes as repositorio_canjes
from aplicacion.servicios.privacidad import enmascarar

_CODIGO = re.compile(r"^AC[A-Z0-9]{8}$")


def normalizar_codigo(texto: str) -> str:
    """Acepta el código en minúsculas, con espacios o sin guiones, y lo devuelve como AC-XXXX-XXXX."""
    limpio = re.sub(r"[\s-]", "", texto).upper()
    if not _CODIGO.match(limpio):
        # Un texto que no puede ser un código se responde igual que un código inexistente
        raise ErrorNegocio(50708, "El código de canje no existe", 404)
    return f"AC-{limpio[2:6]}-{limpio[6:]}"


def _para_caja(fila: dict[str, Any]) -> dict[str, Any]:
    return {**fila, "dni": enmascarar(fila["dni"])}


def consultar(conn: pyodbc.Connection, codigo: str) -> dict[str, Any]:
    return _para_caja(repositorio_canjes.consultar_codigo(conn, normalizar_codigo(codigo)))


def usar(conn: pyodbc.Connection, codigo: str, referencia: str) -> dict[str, Any]:
    return _para_caja(repositorio_canjes.usar_codigo(conn, normalizar_codigo(codigo), referencia))
