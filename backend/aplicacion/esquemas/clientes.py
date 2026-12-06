import re
from datetime import date, datetime

from pydantic import BaseModel, Field, field_validator

_CORREO = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")
_DNI = re.compile(r"^[A-Za-z0-9]{8,15}$")
_TELEFONO = re.compile(r"^\+?[0-9 ]{6,20}$")


def _validar_correo(valor: str) -> str:
    valor = valor.strip().lower()
    if not _CORREO.match(valor):
        raise ValueError("El correo no es válido")
    return valor


def _validar_telefono(valor: str) -> str:
    valor = valor.strip()
    if not _TELEFONO.match(valor):
        raise ValueError("El teléfono debe tener entre 6 y 20 dígitos")
    return valor


def validar_dni(valor: str) -> str:
    valor = valor.strip()
    if not _DNI.match(valor):
        raise ValueError("El DNI debe tener entre 8 y 15 letras o números")
    return valor


def validar_contrasena(valor: str) -> str:
    """Regla de la contraseña inicial (también se usa al activar un cliente sin acceso)."""
    if len(valor) < 8 or not re.search(r"[A-Za-z]", valor) or not re.search(r"[0-9]", valor):
        raise ValueError("La contraseña inicial debe tener al menos 8 caracteres y combinar letras y números")
    return valor


class ClienteContactoEntrada(BaseModel):
    nombres: str = Field(min_length=1, max_length=80)
    apellidos: str = Field(min_length=1, max_length=100)
    telefono: str
    correo: str = Field(max_length=100)

    @field_validator("nombres", "apellidos")
    @classmethod
    def _sin_espacios_extremos(cls, v: str) -> str:
        v = v.strip()
        if not v:
            raise ValueError("Este campo es obligatorio")
        return v

    @field_validator("telefono")
    @classmethod
    def _telefono(cls, v: str) -> str:
        return _validar_telefono(v)

    @field_validator("correo")
    @classmethod
    def _correo(cls, v: str) -> str:
        return _validar_correo(v)


class ClienteCrearEntrada(ClienteContactoEntrada):
    dni: str
    password: str = Field(max_length=128)
    dni_referente: str | None = None
    # El cliente aceptó el tratamiento de sus datos personales (Ley 29733)
    consentimiento: bool = Field(default=False, validate_default=True)

    @field_validator("consentimiento")
    @classmethod
    def _consentimiento(cls, v: bool) -> bool:
        if not v:
            raise ValueError("Falta el consentimiento del cliente para el tratamiento de sus datos")
        return v

    @field_validator("dni")
    @classmethod
    def _dni(cls, v: str) -> str:
        return validar_dni(v)

    @field_validator("dni_referente")
    @classmethod
    def _dni_referente(cls, v: str | None) -> str | None:
        v = (v or "").strip()
        return v or None

    @field_validator("password")
    @classmethod
    def _password(cls, v: str) -> str:
        return validar_contrasena(v)


class ClienteResumenSalida(BaseModel):
    """Fila de la búsqueda de clientes. DNI y teléfono pueden venir enmascarados según el rol."""

    id_cliente: int
    dni: str
    nombres: str
    apellidos: str
    telefono: str
    correo: str
    fecha_registro: date
    estado: str
    segmento: str | None
    saldo: int


class ClientePerfilSalida(BaseModel):
    id_cliente: int
    id_usuario: int  # para que el Administrador bloquee o desbloquee el acceso
    dni: str
    nombres: str
    apellidos: str
    telefono: str
    correo: str
    fecha_registro: date
    estado: str
    segmento: str | None
    saldo: int
    id_referente: int | None
    dni_referente: str | None
    nombre_referente: str | None


class VisitaEntrada(BaseModel):
    id_juego: int | None = None


class VisitaRegistradaSalida(BaseModel):
    id_visita: int
    puntos_otorgados: int
    puntos_referente: int


class VisitaSalida(BaseModel):
    id_visita: int
    fecha_visita: datetime
    estado: str
    juego: str | None
    empleado: str | None


class ActivacionEntrada(BaseModel):
    """Contraseña para dar acceso a un cliente sin acceso (por ejemplo, importado por CSV)."""

    password: str = Field(max_length=128)

    @field_validator("password")
    @classmethod
    def _password(cls, v: str) -> str:
        return validar_contrasena(v)


class DatosContactoClienteEntrada(BaseModel):
    """Lo que el cliente puede cambiar de sí mismo desde «Mis datos»."""

    telefono: str
    correo: str = Field(max_length=100)

    @field_validator("telefono")
    @classmethod
    def _telefono(cls, v: str) -> str:
        return _validar_telefono(v)

    @field_validator("correo")
    @classmethod
    def _correo(cls, v: str) -> str:
        return _validar_correo(v)
