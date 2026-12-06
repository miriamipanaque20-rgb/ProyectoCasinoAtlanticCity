"""Perfiles de clientes y visitas, para Servicio al Cliente y el Administrador."""

from typing import Any

import pyodbc

from aplicacion.esquemas.clientes import ClienteContactoEntrada, ClienteCrearEntrada
from aplicacion.esquemas.comun import Pagina
from aplicacion.nucleo.errores import ErrorNegocio
from aplicacion.nucleo.seguridad import cifrar_contrasena
from aplicacion.nucleo.sesion import UsuarioActual
from aplicacion.repositorios import clientes as repo
from aplicacion.servicios.paginacion import paginar
from aplicacion.servicios.privacidad import datos_cliente_para


def _no_encontrado() -> ErrorNegocio:
    return ErrorNegocio(50104, "Cliente no encontrado", 404)


def buscar(
    conn: pyodbc.Connection, usuario: UsuarioActual, texto: str | None, pagina: int, tamano: int
) -> Pagina[dict]:
    filas = repo.buscar(conn, texto, pagina, tamano)
    return paginar(filas, pagina, tamano, lambda f: datos_cliente_para(usuario, f))


def obtener_perfil(conn: pyodbc.Connection, usuario: UsuarioActual, id_cliente: int) -> dict[str, Any]:
    fila = repo.obtener_perfil(conn, id_cliente)
    if not fila:
        raise _no_encontrado()
    return datos_cliente_para(usuario, fila)


def registrar(conn: pyodbc.Connection, usuario: UsuarioActual, datos: ClienteCrearEntrada) -> dict[str, Any]:
    creado = repo.registrar(
        conn,
        dni=datos.dni,
        nombres=datos.nombres,
        apellidos=datos.apellidos,
        telefono=datos.telefono,
        correo=datos.correo,
        password_hash=cifrar_contrasena(datos.password),
        dni_referente=datos.dni_referente,
        consentimiento=datos.consentimiento,
    )
    return obtener_perfil(conn, usuario, creado["id_cliente"])


def actualizar(
    conn: pyodbc.Connection, usuario: UsuarioActual, id_cliente: int, datos: ClienteContactoEntrada
) -> dict[str, Any]:
    repo.actualizar(
        conn, id_cliente, nombres=datos.nombres, apellidos=datos.apellidos, telefono=datos.telefono, correo=datos.correo
    )
    return obtener_perfil(conn, usuario, id_cliente)


def registrar_visita(
    conn: pyodbc.Connection, usuario: UsuarioActual, id_cliente: int, id_juego: int | None
) -> dict[str, Any]:
    # El Administrador no es empleado: la visita queda sin empleado asociado
    return repo.registrar_visita(conn, id_cliente, usuario.id_empleado, id_juego)


def listar_visitas(conn: pyodbc.Connection, id_cliente: int, pagina: int, tamano: int) -> Pagina[dict]:
    return paginar(repo.listar_visitas(conn, id_cliente, pagina, tamano), pagina, tamano)
