"""Reúne las rutas de todas las áreas bajo el prefijo de la API (/api/v1)."""

from fastapi import APIRouter

from aplicacion.rutas import (
    adjuntos,
    administracion,
    autenticacion,
    automatizacion,
    casos,
    catalogos,
    clientes,
    estado,
    marketing,
    portal_cliente,
    promociones,
    reportes,
    sistemas_externos,
)

rutas_api = APIRouter()
rutas_api.include_router(estado.router)
rutas_api.include_router(autenticacion.router)
rutas_api.include_router(catalogos.router)
rutas_api.include_router(clientes.router)
rutas_api.include_router(portal_cliente.router)
rutas_api.include_router(casos.router)
rutas_api.include_router(adjuntos.router)
rutas_api.include_router(marketing.router)
rutas_api.include_router(promociones.router)
rutas_api.include_router(reportes.router)
rutas_api.include_router(automatizacion.router)
rutas_api.include_router(sistemas_externos.router)
rutas_api.include_router(administracion.router)
