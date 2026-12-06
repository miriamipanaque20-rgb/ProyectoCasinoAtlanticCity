import json
from datetime import date, datetime
from decimal import Decimal
from typing import Literal

from pydantic import BaseModel, Field, field_validator, model_validator

from aplicacion.esquemas.portal_cliente import AplicaA

EstadoPromocion = Literal["Borrador", "Aprobada", "Activa", "Finalizada", "Agotada", "Suspendida"]


class PromocionEntrada(BaseModel):
    """Datos que Marketing completa al crear o editar una promoción (Anexo 6.3)."""

    codigo: str = Field(min_length=1, max_length=20)
    nombre: str = Field(min_length=1, max_length=100)
    descripcion: str = Field(min_length=1, max_length=500)
    descuento: Decimal = Field(ge=0, le=100, max_digits=5, decimal_places=2)
    puntos_requeridos: int = Field(ge=0)
    cupos: int = Field(ge=1)
    fecha_inicio: date
    fecha_fin: date
    segmentos: list[int] = Field(min_length=1)
    aplica_a: AplicaA = "Todos"
    tope_descuento: Decimal | None = Field(default=None, gt=0, le=100000, max_digits=8, decimal_places=2)
    id_juego: int | None = None

    @field_validator("codigo")
    @classmethod
    def _codigo(cls, v: str) -> str:
        v = v.strip().upper()
        if not v:
            raise ValueError("El código es obligatorio")
        return v

    @field_validator("nombre", "descripcion")
    @classmethod
    def _texto(cls, v: str) -> str:
        v = v.strip()
        if not v:
            raise ValueError("Este campo es obligatorio")
        return v

    @field_validator("segmentos")
    @classmethod
    def _segmentos(cls, v: list[int]) -> list[int]:
        return sorted(set(v))

    @model_validator(mode="after")
    def _fechas(self) -> "PromocionEntrada":
        if self.fecha_fin < self.fecha_inicio:
            raise ValueError("La fecha de fin no puede ser anterior a la fecha de inicio")
        return self


class PromocionGestionSalida(BaseModel):
    """Fila de la lista de promociones para Marketing y el Administrador."""

    id_promocion: int
    codigo: str
    nombre: str
    descuento: Decimal
    puntos_requeridos: int
    cupos: int
    cupos_disponibles: int
    canjes: int
    fecha_inicio: date
    fecha_fin: date
    estado: EstadoPromocion
    autor: str | None
    segmentos: str | None
    observacion_revision: str | None
    fecha_aprobacion: datetime | None
    aplica_a: AplicaA = "Todos"
    tope_descuento: Decimal | None = None
    id_juego: int | None = None
    juego: str | None = None
    motivo_suspension: str | None = None
    fecha_suspension: datetime | None = None


class PromocionDetalleSalida(PromocionGestionSalida):
    descripcion: str
    ids_segmentos: list[int]

    @model_validator(mode="before")
    @classmethod
    def _ids(cls, datos: dict) -> dict:
        if isinstance(datos, dict) and "segmentos_json" in datos:
            datos = {**datos, "ids_segmentos": json.loads(datos["segmentos_json"] or "[]")}
        return datos


class DevolucionEntrada(BaseModel):
    observacion: str = Field(max_length=500)

    @field_validator("observacion")
    @classmethod
    def _obligatoria(cls, v: str) -> str:
        v = v.strip()
        if not v:
            raise ValueError("La observación es obligatoria para devolver la promoción")
        return v


class AprobacionSalida(BaseModel):
    """Resultado de aprobar, suspender o reactivar: estado final y avisos creados."""

    id_promocion: int
    estado: EstadoPromocion
    avisos: int


class SuspensionEntrada(BaseModel):
    motivo: str = Field(max_length=300)

    @field_validator("motivo")
    @classmethod
    def _obligatorio(cls, v: str) -> str:
        v = v.strip()
        if not v:
            raise ValueError("El motivo es obligatorio para suspender la promoción")
        return v
