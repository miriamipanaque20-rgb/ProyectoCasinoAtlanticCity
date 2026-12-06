import asyncio
import contextlib
from collections.abc import AsyncIterator

import pyodbc
from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.middleware.httpsredirect import HTTPSRedirectMiddleware

from aplicacion.nucleo.configuracion import obtener_configuracion
from aplicacion.nucleo.errores import (
    ErrorNegocio,
    manejar_error_negocio,
    manejar_error_pyodbc,
    manejar_error_validacion,
)
from aplicacion.nucleo.tareas_programadas import bucle_tareas
from aplicacion.rutas.registro import rutas_api


@contextlib.asynccontextmanager
async def ciclo_de_vida(_: FastAPI) -> AsyncIterator[None]:
    tarea = asyncio.create_task(bucle_tareas()) if obtener_configuracion().TAREAS_PROGRAMADAS else None
    try:
        yield
    finally:
        if tarea:
            tarea.cancel()
            with contextlib.suppress(asyncio.CancelledError):
                await tarea


def crear_aplicacion() -> FastAPI:
    configuracion = obtener_configuracion()
    if not configuracion.SECRET_KEY and configuracion.es_produccion:
        raise RuntimeError("SECRET_KEY es obligatoria en producción.")

    app = FastAPI(title=configuracion.APP_NAME, version="0.2.0", lifespan=ciclo_de_vida)

    if configuracion.es_produccion:
        # RNF04: fuera de desarrollo solo se acepta HTTPS
        app.add_middleware(HTTPSRedirectMiddleware)

        @app.middleware("http")
        async def hsts(request: Request, call_next):
            respuesta = await call_next(request)
            respuesta.headers["Strict-Transport-Security"] = "max-age=31536000; includeSubDomains"
            return respuesta

    app.add_middleware(
        CORSMiddleware,
        allow_origins=configuracion.CORS_ORIGINS,
        allow_credentials=False,
        allow_methods=["GET", "POST", "PUT", "PATCH"],
        allow_headers=["Authorization", "Content-Type"],
    )

    app.add_exception_handler(ErrorNegocio, manejar_error_negocio)
    app.add_exception_handler(pyodbc.Error, manejar_error_pyodbc)
    app.add_exception_handler(RequestValidationError, manejar_error_validacion)
    app.include_router(rutas_api, prefix=configuracion.API_PREFIX)
    return app


app = crear_aplicacion()
