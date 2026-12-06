"""Traducción de los errores de negocio de SQL Server (THROW 50xxx) a respuestas HTTP.

Rangos de códigos: 501xx clientes, 502xx visitas y puntos, 503xx casos, 504xx adjuntos,
506xx promociones, 507xx canjes, 508xx segmentacion y avisos, 509xx comprobantes,
509[2-9]x reportes.
"""

import re

import pyodbc
from fastapi import Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse

# El recurso principal de la petición no existe -> 404.
# (Una categoría, juego o empleado inexistente enviado en el cuerpo es un dato inválido -> 422.)
_NO_ENCONTRADO = {50104, 50121, 50201, 50301, 50308, 50609, 50701, 50706, 50708, 50906, 50106}
# Conflictos con datos existentes -> 409
_CONFLICTO = {
    50101, 50102, 50105, 50123, 50309, 50317, 50319,
    50601, 50610, 50611, 50614, 50618, 50620,
    50704, 50705, 50709, 50710,
    50901, 50907,
}  # fmt: skip

_PATRON_CODIGO = re.compile(r"\((5\d{4})\)")
_PATRON_MENSAJE = re.compile(r"\[SQL Server\](.*?)\s*\(5\d{4}\)")


class ErrorNegocio(Exception):
    """Error de una regla de negocio, con su código y el estado HTTP que le corresponde."""

    def __init__(self, codigo: int, mensaje: str, estado_http: int):
        super().__init__(mensaje)
        self.codigo = codigo
        self.mensaje = mensaje
        self.estado_http = estado_http


def estado_http_para(codigo: int) -> int:
    if codigo in _NO_ENCONTRADO:
        return 404
    if codigo in _CONFLICTO:
        return 409
    return 422


def desde_pyodbc(error: pyodbc.Error) -> ErrorNegocio | None:
    """Devuelve un ErrorNegocio si el error de pyodbc viene de un THROW 50xxx; si no, None."""
    texto = " ".join(str(a) for a in error.args)
    codigo = _PATRON_CODIGO.search(texto)
    if not codigo:
        return None
    numero = int(codigo.group(1))
    mensaje = _PATRON_MENSAJE.search(texto)
    texto_mensaje = mensaje.group(1).strip() if mensaje else "Operación no permitida"
    return ErrorNegocio(numero, texto_mensaje, estado_http_para(numero))


async def manejar_error_negocio(_: Request, exc: ErrorNegocio) -> JSONResponse:
    return JSONResponse(status_code=exc.estado_http, content={"detail": exc.mensaje, "codigo": exc.codigo})


async def manejar_error_validacion(_: Request, exc: RequestValidationError) -> JSONResponse:
    """Errores de validación de datos con el mismo formato que los de negocio, más el detalle por campo."""
    errores = []
    for e in exc.errors():
        campo = ".".join(str(p) for p in e.get("loc", ()) if p not in ("body", "query", "path"))
        mensaje = str(e.get("msg", "Dato no válido")).removeprefix("Value error, ")
        errores.append({"campo": campo, "mensaje": mensaje})
    principal = errores[0]["mensaje"] if errores else "Datos no válidos"
    return JSONResponse(status_code=422, content={"detail": principal, "errores": errores})


async def manejar_error_pyodbc(_: Request, exc: pyodbc.Error) -> JSONResponse:
    negocio = desde_pyodbc(exc)
    if negocio:
        return await manejar_error_negocio(_, negocio)
    # Errores técnicos: no se expone el detalle interno
    return JSONResponse(status_code=503, content={"detail": "La base de datos no está disponible. Intente más tarde."})
