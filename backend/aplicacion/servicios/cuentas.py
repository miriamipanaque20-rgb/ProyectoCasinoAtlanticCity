"""Contraseñas, empleados, bloqueo de accesos y bitácora."""

from datetime import date
from typing import Any

import pyodbc

from aplicacion.esquemas.comun import Pagina
from aplicacion.esquemas.cuentas import EmpleadoEntrada
from aplicacion.nucleo import seguridad
from aplicacion.nucleo.errores import ErrorNegocio
from aplicacion.nucleo.sesion import UsuarioActual
from aplicacion.repositorios import auditoria as repositorio_auditoria
from aplicacion.repositorios import clientes as repositorio_clientes
from aplicacion.repositorios import usuarios as repositorio_usuarios
from aplicacion.servicios import auditoria
from aplicacion.servicios.paginacion import paginar


def cambiar_propia(conn: pyodbc.Connection, usuario: UsuarioActual, actual: str, nueva: str) -> None:
    credencial = repositorio_usuarios.obtener_credencial(conn, usuario.id_usuario)
    if not credencial or not seguridad.verificar_contrasena(actual, credencial["password_hash"]):
        raise ErrorNegocio(0, "La contraseña actual no es correcta", 422)
    repositorio_usuarios.actualizar_contrasena(conn, usuario.id_usuario, seguridad.cifrar_contrasena(nueva), False)
    auditoria.registrar(
        conn, usuario, auditoria.CAMBIO_PASSWORD, "Usuario", usuario.id_usuario, "Cambio de la propia contraseña"
    )


def restablecer_cliente(conn: pyodbc.Connection, usuario: UsuarioActual, id_cliente: int, temporal: str) -> None:
    perfil = repositorio_clientes.obtener_perfil(conn, id_cliente)
    if not perfil:
        raise ErrorNegocio(50104, "Cliente no encontrado", 404)
    repositorio_usuarios.actualizar_contrasena(conn, perfil["id_usuario"], seguridad.cifrar_contrasena(temporal), True)
    auditoria.registrar(
        conn,
        usuario,
        auditoria.RESTABLECIMIENTO_PASSWORD,
        "Cliente",
        id_cliente,
        f"Contraseña temporal para {perfil['nombres']} {perfil['apellidos']}; debe cambiarla al ingresar",
    )


def restablecer_usuario(conn: pyodbc.Connection, usuario: UsuarioActual, id_usuario: int, temporal: str) -> None:
    repositorio_usuarios.actualizar_contrasena(conn, id_usuario, seguridad.cifrar_contrasena(temporal), True)
    auditoria.registrar(
        conn,
        usuario,
        auditoria.RESTABLECIMIENTO_PASSWORD,
        "Usuario",
        id_usuario,
        "Contraseña temporal; debe cambiarla al ingresar",
    )


def cambiar_estado(conn: pyodbc.Connection, usuario: UsuarioActual, id_usuario: int, estado: str) -> dict[str, Any]:
    fila = repositorio_usuarios.cambiar_estado(conn, id_usuario, estado, usuario.id_usuario)
    accion = auditoria.BLOQUEO_USUARIO if estado == "Inactivo" else auditoria.DESBLOQUEO_USUARIO
    auditoria.registrar(conn, usuario, accion, "Usuario", id_usuario, f"{fila['rol']} pasa a {estado}")
    return fila


def listar_empleados(
    conn: pyodbc.Connection, id_gerencia: int | None, texto: str | None, pagina: int, tamano: int
) -> Pagina[dict]:
    return paginar(repositorio_usuarios.listar_empleados(conn, id_gerencia, texto, pagina, tamano), pagina, tamano)


def registrar_empleado(conn: pyodbc.Connection, usuario: UsuarioActual, datos: EmpleadoEntrada) -> dict[str, Any]:
    creado = repositorio_usuarios.registrar_empleado(
        conn,
        nombres=datos.nombres,
        apellidos=datos.apellidos,
        cargo=datos.cargo,
        id_gerencia=datos.id_gerencia,
        correo=datos.correo,
        password_hash=seguridad.cifrar_contrasena(datos.password),
    )
    auditoria.registrar(
        conn,
        usuario,
        auditoria.REGISTRO_EMPLEADO,
        "Empleado",
        creado["codigo_empleado"],
        f"{datos.nombres} {datos.apellidos}, {datos.cargo}",
    )
    return creado


def listar_auditoria(
    conn: pyodbc.Connection,
    desde: date | None,
    hasta: date | None,
    accion: str | None,
    texto: str | None,
    pagina: int,
    tamano: int,
) -> Pagina[dict]:
    return paginar(repositorio_auditoria.listar(conn, desde, hasta, accion, texto, pagina, tamano), pagina, tamano)
