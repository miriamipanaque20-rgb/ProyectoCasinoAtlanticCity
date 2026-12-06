from datetime import datetime
from typing import Literal

from pydantic import BaseModel, Field

Rol = Literal["Cliente", "Empleado", "Administrador"]
# Vista de destino después del ingreso
Vista = Literal["cliente", "servicio-cliente", "marketing", "desarrollo-negocios", "automatizacion", "gerencia"]


class IngresoClienteEntrada(BaseModel):
    correo: str = Field(min_length=1, max_length=100)
    password: str = Field(min_length=1, max_length=128)


class IngresoEmpleadoEntrada(BaseModel):
    id_gerencia: int
    codigo_empleado: str = Field(min_length=1, max_length=20)
    password: str = Field(min_length=1, max_length=128)


class UsuarioSesion(BaseModel):
    id_usuario: int
    rol: Rol
    nombre: str
    vista: Vista
    id_cliente: int | None = None
    id_empleado: int | None = None
    id_gerencia: int | None = None
    gerencia: str | None = None
    # Contraseña asignada por otra persona: el portal obliga a cambiarla
    cambio_obligatorio: bool = False
    # Cliente sin consentimiento registrado: debe aceptarlo al ingresar
    requiere_consentimiento: bool = False


class SesionSalida(BaseModel):
    access_token: str
    token_type: Literal["bearer"] = "bearer"
    expira_en: datetime
    usuario: UsuarioSesion
