import pyodbc
from fastapi import APIRouter, Depends, status

from aplicacion.esquemas.autenticacion import IngresoClienteEntrada, IngresoEmpleadoEntrada, SesionSalida
from aplicacion.esquemas.cuentas import CambioContrasenaEntrada
from aplicacion.nucleo.base_datos import obtener_conexion
from aplicacion.rutas.dependencias import UsuarioActual, obtener_usuario_actual
from aplicacion.servicios import autenticacion as servicio_autenticacion
from aplicacion.servicios import cuentas as servicio_cuentas

router = APIRouter(prefix="/auth", tags=["autenticación"])


@router.post("/login-cliente", response_model=SesionSalida)
def ingresar_cliente(datos: IngresoClienteEntrada, conn: pyodbc.Connection = Depends(obtener_conexion)) -> SesionSalida:
    """Ingreso con correo y contraseña (rol Cliente o Administrador)."""
    return servicio_autenticacion.ingresar_cliente(conn, datos.correo, datos.password)


@router.post("/login-empleado", response_model=SesionSalida)
def ingresar_empleado(
    datos: IngresoEmpleadoEntrada, conn: pyodbc.Connection = Depends(obtener_conexion)
) -> SesionSalida:
    """Ingreso con gerencia, código de empleado y contraseña (rol Empleado)."""
    return servicio_autenticacion.ingresar_empleado(conn, datos.id_gerencia, datos.codigo_empleado, datos.password)


@router.post("/cambiar-contrasena", status_code=status.HTTP_204_NO_CONTENT)
def cambiar_contrasena(
    datos: CambioContrasenaEntrada,
    usuario: UsuarioActual = Depends(obtener_usuario_actual),
    conn: pyodbc.Connection = Depends(obtener_conexion),
) -> None:
    """Cualquier usuario con sesión cambia su contraseña indicando la actual."""
    servicio_cuentas.cambiar_propia(conn, usuario, datos.actual, datos.nueva)
