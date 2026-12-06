"""Utilidades compartidas por las pruebas: tokens de sesión de cada perfil y errores de SQL Server."""

import pyodbc

from aplicacion.nucleo import seguridad


def error_sql(mensaje: str, codigo: int) -> pyodbc.ProgrammingError:
    """Reproduce el formato real con que pyodbc entrega un THROW 50xxx de SQL Server."""
    return pyodbc.ProgrammingError(
        "42000", f"[42000] [Microsoft][ODBC Driver 18 for SQL Server][SQL Server]{mensaje} ({codigo}) (SQLExecDirectW)"
    )


PERFILES = {
    "cliente": {"sub": "2", "rol": "Cliente", "id_cliente": 1},
    "cliente2": {"sub": "3", "rol": "Cliente", "id_cliente": 2},
    "servicio": {"sub": "5", "rol": "Empleado", "id_empleado": 2, "gerencia": "Servicio al Cliente"},
    "marketing": {"sub": "6", "rol": "Empleado", "id_empleado": 3, "gerencia": "Marketing"},
    "operaciones": {"sub": "4", "rol": "Empleado", "id_empleado": 1, "gerencia": "Operaciones"},
    "desarrollo": {"sub": "7", "rol": "Empleado", "id_empleado": 4, "gerencia": "Desarrollo de Negocios"},
    "ti": {"sub": "8", "rol": "Empleado", "id_empleado": 5, "gerencia": "TI"},
    "rrhh": {"sub": "9", "rol": "Empleado", "id_empleado": 6, "gerencia": "RRHH"},
    "admin": {"sub": "1", "rol": "Administrador"},
}


def token(perfil: str) -> str:
    return seguridad.crear_token(PERFILES[perfil])[0]


def cabecera(perfil: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token(perfil)}"}


def estados_activos(_conn, id_usuario: int) -> dict:
    """Simula usp_Auth_ObtenerEstadoUsuario: todos los perfiles de prueba están activos."""
    rol = next(p["rol"] for p in PERFILES.values() if p["sub"] == str(id_usuario))
    return {"id_usuario": id_usuario, "estado": "Activo", "rol": rol}
