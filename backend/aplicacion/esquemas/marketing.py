from datetime import date, datetime
from decimal import Decimal
from typing import Literal

from pydantic import BaseModel


class SegmentoResumenSalida(BaseModel):
    id_segmento: int
    segmento: str
    clientes: int


class EjecucionSalida(BaseModel):
    id_ejecucion: int | None = None
    fecha: datetime | None = None
    origen: Literal["Automatico", "Manual"] | None = None
    clientes_evaluados: int | None = None
    cambios: int | None = None


class SegmentosSalida(BaseModel):
    segmentos: list[SegmentoResumenSalida]
    ultima_ejecucion: EjecucionSalida | None


class ClienteSegmentoSalida(BaseModel):
    """Fila para Marketing: sin DNI, teléfono ni gasto (Anexo 6.6)."""

    id_cliente: int
    nombres: str
    apellidos: str
    id_segmento: int
    segmento: str
    segmento_desde: date
    visitas_90: int
    id_juego_afinidad: int | None
    afinidad: str | None


class ClienteSegmentoAdminSalida(ClienteSegmentoSalida):
    """Fila para el Administrador: agrega el gasto de los últimos 90 días."""

    gasto_90: Decimal


class RecalculoSalida(BaseModel):
    id_ejecucion: int
    clientes_evaluados: int
    cambios: int


class ResumenMarketingSalida(BaseModel):
    clientes: int
    por_aprobar: int
    activas: int
    canjes_mes: int
    segmentos: list[SegmentoResumenSalida]
    ultima_ejecucion: EjecucionSalida | None
