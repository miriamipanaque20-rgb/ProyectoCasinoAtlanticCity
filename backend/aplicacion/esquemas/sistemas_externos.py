"""Integración con sistemas externos: validación de códigos de canje por la caja."""

from datetime import date, datetime

from pydantic import BaseModel, Field, field_validator

from aplicacion.esquemas.portal_cliente import AplicaA, EstadoCodigo


class CodigoExternoSalida(BaseModel):
    codigo: str
    estado_codigo: EstadoCodigo
    descuento: float
    aplica_a: AplicaA  # consumo al que se aplica el descuento
    tope_descuento: float | None  # descuento máximo en soles; None si no tiene tope
    codigo_promocion: str
    promocion: str
    vence: date
    fecha_canje: datetime
    fecha_uso: datetime | None
    referencia_uso: str | None
    cliente: str
    dni: str  # siempre enmascarado: la caja no necesita el DNI completo


class UsoCodigoEntrada(BaseModel):
    referencia: str = Field(max_length=100, description="Referencia del pago en la caja, por ejemplo el ticket")

    @field_validator("referencia")
    @classmethod
    def _referencia(cls, v: str) -> str:
        v = v.strip()
        if not v:
            raise ValueError("Indica la referencia del pago")
        return v
