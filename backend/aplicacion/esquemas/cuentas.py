"""Cuentas de usuario, empleados y bitácora."""

from datetime import datetime
from typing import Literal

from pydantic import BaseModel, Field, field_validator, model_validator

from aplicacion.esquemas.clientes import _validar_correo, validar_contrasena


class CambioContrasenaEntrada(BaseModel):
    actual: str = Field(min_length=1, max_length=128)
    nueva: str = Field(max_length=128)

    @field_validator("nueva")
    @classmethod
    def _nueva(cls, v: str) -> str:
        return validar_contrasena(v)

    @model_validator(mode="after")
    def _distinta(self) -> "CambioContrasenaEntrada":
        if self.actual == self.nueva:
            raise ValueError("La contraseña nueva debe ser distinta de la actual")
        return self


class ContrasenaTemporalEntrada(BaseModel):
    password: str = Field(max_length=128)

    @field_validator("password")
    @classmethod
    def _password(cls, v: str) -> str:
        return validar_contrasena(v)


class EstadoUsuarioEntrada(BaseModel):
    estado: Literal["Activo", "Inactivo"]


class EstadoUsuarioSalida(BaseModel):
    id_usuario: int
    estado: str
    rol: str


class EmpleadoEntrada(ContrasenaTemporalEntrada):
    nombres: str = Field(min_length=1, max_length=80)
    apellidos: str = Field(min_length=1, max_length=100)
    cargo: str = Field(min_length=1, max_length=50)
    id_gerencia: int
    correo: str = Field(max_length=100)

    @field_validator("nombres", "apellidos", "cargo")
    @classmethod
    def _obligatorio(cls, v: str) -> str:
        v = v.strip()
        if not v:
            raise ValueError("Este campo es obligatorio")
        return v

    @field_validator("correo")
    @classmethod
    def _correo(cls, v: str) -> str:
        return _validar_correo(v)


class EmpleadoSalida(BaseModel):
    id_empleado: int
    codigo_empleado: str
    nombres: str
    apellidos: str
    cargo: str
    id_gerencia: int
    gerencia: str
    id_usuario: int
    correo: str
    estado: str
    bloqueado_por_intentos: bool
    debe_cambiar_password: bool


class EmpleadoRegistradoSalida(BaseModel):
    id_empleado: int
    codigo_empleado: str
    id_usuario: int


class AuditoriaSalida(BaseModel):
    id_auditoria: int
    fecha: datetime
    id_usuario: int | None
    actor: str
    accion: str
    entidad: str | None
    id_entidad: str | None
    detalle: str | None
