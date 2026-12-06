"""Comprobantes de consumo y puntos por consumo (Anexo 6.2)."""

import re
from datetime import date, datetime
from decimal import Decimal
from typing import Literal

from pydantic import BaseModel, Field, field_validator

_NUMERO = re.compile(r"^[A-Z][0-9]{3}-[0-9]{1,8}$")


class ComprobanteEntrada(BaseModel):
    tipo: Literal["Boleta", "Factura"]
    numero: str = Field(max_length=13)
    fecha_emision: date
    total: Decimal = Field(max_digits=12, decimal_places=2)

    @field_validator("numero")
    @classmethod
    def _numero(cls, v: str) -> str:
        v = v.strip().upper()
        if not _NUMERO.match(v):
            raise ValueError("El número debe tener el formato serie-correlativo, por ejemplo B001-000123")
        return v

    @field_validator("fecha_emision")
    @classmethod
    def _fecha(cls, v: date) -> date:
        if v > date.today():
            raise ValueError("La fecha de emisión no puede ser posterior a hoy")
        return v

    @field_validator("total")
    @classmethod
    def _total(cls, v: Decimal) -> Decimal:
        if v <= 0:
            raise ValueError("El total debe ser mayor que cero")
        return v


class ComprobanteSalida(BaseModel):
    id_comprobante: int
    tipo: str
    numero: str
    fecha_emision: date
    total: Decimal
    puntos: int
    estado: Literal["Vigente", "Anulado"] = "Vigente"
    motivo_anulacion: str | None = None
    fecha_anulacion: datetime | None = None


class ComprobanteRegistradoSalida(BaseModel):
    id_comprobante: int
    puntos: int
    saldo: int


def _motivo_obligatorio(v: str) -> str:
    v = v.strip()
    if not v:
        raise ValueError("El motivo es obligatorio")
    return v


class AnulacionEntrada(BaseModel):
    """Anulación de un comprobante: el motivo es obligatorio."""

    motivo: str = Field(max_length=300)

    @field_validator("motivo")
    @classmethod
    def _motivo(cls, v: str) -> str:
        return _motivo_obligatorio(v)


class AnulacionSalida(BaseModel):
    id_comprobante: int
    numero: str
    puntos_descontados: int
    saldo: int


class AjustePuntosEntrada(BaseModel):
    """Ajuste manual de puntos por el Administrador."""

    puntos: int = Field(ge=-10000, le=10000)
    motivo: str = Field(max_length=300)

    @field_validator("motivo")
    @classmethod
    def _motivo(cls, v: str) -> str:
        return _motivo_obligatorio(v)

    @field_validator("puntos")
    @classmethod
    def _no_cero(cls, v: int) -> int:
        if v == 0:
            raise ValueError("Indica una cantidad de puntos distinta de cero")
        return v


class AjustePuntosSalida(BaseModel):
    saldo: int
