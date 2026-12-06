from datetime import datetime
from typing import Literal

from pydantic import BaseModel, Field, field_validator

TipoCaso = Literal["Queja", "Solicitud", "Problema"]
EstadoCaso = Literal["Pendiente", "En proceso", "Resuelta"]


class CasoRegistradoSalida(BaseModel):
    id_incidencia: int
    numero_caso: str


class CasoResumenSalida(BaseModel):
    """Fila de "Mis casos" y de la bandeja de Servicio al Cliente."""

    id_incidencia: int
    numero_caso: str
    tipo: TipoCaso
    categoria: str
    asunto: str
    estado: EstadoCaso
    fecha_registro: datetime
    fecha_cierre: datetime | None
    id_cliente: int | None = None
    cliente: str | None = None
    responsable: str | None = None


class HistorialSalida(BaseModel):
    id_historial: int
    estado_anterior: EstadoCaso | None
    estado_nuevo: EstadoCaso
    comentario: str | None
    fecha_cambio: datetime
    empleado: str | None
    tipo: Literal["Estado", "Comentario"] = "Estado"
    es_cliente: bool = False  # el autor es el cliente (comentario o reapertura)
    cliente: str | None = None


class AdjuntoSalida(BaseModel):
    id_adjunto: int
    nombre_archivo: str
    tipo_archivo: Literal["PDF", "JPG", "PNG"]
    fecha_carga: datetime


class CasoDetalleSalida(BaseModel):
    id_incidencia: int
    numero_caso: str
    tipo: TipoCaso
    id_categoria: int
    categoria: str
    asunto: str
    descripcion: str
    estado: EstadoCaso
    respuesta_solucion: str | None
    fecha_registro: datetime
    fecha_cierre: datetime | None
    id_cliente: int
    cliente: str
    dni_cliente: str
    id_responsable: int | None
    responsable: str | None
    historial: list[HistorialSalida]
    adjuntos: list[AdjuntoSalida]


class CambioEstadoEntrada(BaseModel):
    estado: EstadoCaso
    respuesta: str | None = Field(None, max_length=500)
    comentario: str | None = Field(None, max_length=500)


class ResumenServicioSalida(BaseModel):
    casos_abiertos: int
    resueltos_mes: int
    horas_promedio: float | None
    recientes: list[CasoResumenSalida]


def _texto_obligatorio(v: str, mensaje: str) -> str:
    v = v.strip()
    if not v:
        raise ValueError(mensaje)
    return v


class ComentarioEntrada(BaseModel):
    """Comentario en un caso abierto."""

    comentario: str = Field(max_length=500)

    @field_validator("comentario")
    @classmethod
    def _obligatorio(cls, v: str) -> str:
        return _texto_obligatorio(v, "Escribe el comentario")


class ReaperturaEntrada(BaseModel):
    """Reapertura de un caso resuelto por el cliente, hasta 15 días después del cierre."""

    motivo: str = Field(max_length=500)

    @field_validator("motivo")
    @classmethod
    def _obligatorio(cls, v: str) -> str:
        return _texto_obligatorio(v, "Cuéntanos por qué reabres el caso")
