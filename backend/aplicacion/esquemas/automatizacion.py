"""Importación y exportación de archivos CSV (Anexo 6.5)."""

from datetime import datetime

from pydantic import BaseModel, Field, field_validator

from aplicacion.esquemas.clientes import ClienteContactoEntrada, validar_dni
from aplicacion.esquemas.comprobantes import ComprobanteEntrada


class FilaImportacionEntrada(ClienteContactoEntrada):
    """Una fila del CSV: mismas reglas que el registro manual de clientes, sin contraseña."""

    dni: str = Field(max_length=15)

    @field_validator("dni")
    @classmethod
    def _dni(cls, v: str) -> str:
        return validar_dni(v)


class FilaRechazadaSalida(BaseModel):
    fila: int
    dni: str | None
    motivo: str


class ResumenImportacionSalida(BaseModel):
    filas_leidas: int
    creados: int
    actualizados: int
    rechazados: int
    errores: list[FilaRechazadaSalida]


class FilaComprobanteEntrada(ComprobanteEntrada):
    """Una fila del CSV de comprobantes, o un comprobante enviado por la caja: mismas reglas que el registro manual."""

    dni: str = Field(max_length=15)

    @field_validator("dni")
    @classmethod
    def _dni(cls, v: str) -> str:
        return validar_dni(v)

    @field_validator("fecha_emision", mode="before")
    @classmethod
    def _fecha_peruana(cls, v: object) -> object:
        """Acepta también DD/MM/AAAA, como la exporta Excel en español."""
        if isinstance(v, str) and "/" in v:
            try:
                return datetime.strptime(v.strip(), "%d/%m/%Y").date()
            except ValueError as exc:
                raise ValueError("La fecha debe ser AAAA-MM-DD o DD/MM/AAAA") from exc
        return v


class ResumenComprobantesSalida(BaseModel):
    filas_leidas: int
    registrados: int
    puntos: int  # puntos abonados en total
    rechazados: int
    errores: list[FilaRechazadaSalida]
