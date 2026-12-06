"""Reporte de clientes más activos (RF05)."""

from datetime import date
from decimal import Decimal
from typing import Literal

from pydantic import BaseModel


class ClienteActivoSalida(BaseModel):
    """Fila del reporte sin datos financieros (Desarrollo de Negocios y Marketing)."""

    posicion: int
    id_cliente: int
    nombres: str
    apellidos: str
    id_segmento: int | None
    segmento: str | None
    visitas: int
    puntos: int
    id_juego: int | None
    juego: str | None


class ClienteActivoAdminSalida(ClienteActivoSalida):
    """Fila del reporte para el Administrador: incluye el gasto del periodo."""

    gasto: Decimal


EstadoPromocion = Literal["Borrador", "Aprobada", "Activa", "Finalizada", "Agotada", "Suspendida"]


class PromocionReporteSalida(BaseModel):
    """Fila del reporte de desempeño de promociones (sin datos sensibles: igual para todos los perfiles)."""

    id_promocion: int
    codigo: str
    nombre: str
    estado: str
    fecha_inicio: date
    fecha_fin: date
    puntos_requeridos: int
    cupos: int
    segmentos: str | None
    canjes_periodo: int
    puntos_canjeados: int
    cupos_usados: int
    porcentaje_uso: Decimal
