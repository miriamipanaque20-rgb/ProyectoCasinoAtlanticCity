"""Comprobantes de consumo y activación de clientes, para Servicio al Cliente y el Administrador."""

from typing import Any

import pyodbc

from aplicacion.esquemas.clientes import ActivacionEntrada
from aplicacion.esquemas.comprobantes import ComprobanteEntrada
from aplicacion.nucleo.seguridad import cifrar_contrasena
from aplicacion.nucleo.sesion import UsuarioActual
from aplicacion.repositorios import clientes as repositorio_clientes
from aplicacion.repositorios import comprobantes as repositorio_comprobantes
from aplicacion.repositorios import puntos as repositorio_puntos
from aplicacion.servicios import clientes as servicio_clientes


def registrar(conn: pyodbc.Connection, id_cliente: int, datos: ComprobanteEntrada) -> dict[str, Any]:
    """Guarda el comprobante y abona +1 punto por cada S/ 10 en la misma transacción (en la base)."""
    return repositorio_comprobantes.registrar(
        conn,
        id_cliente,
        tipo=datos.tipo,
        numero=datos.numero,
        fecha_emision=datos.fecha_emision,
        total=datos.total,
    )


def listar(conn: pyodbc.Connection, id_cliente: int) -> list[dict[str, Any]]:
    return repositorio_comprobantes.listar_por_cliente(conn, id_cliente)


def anular(conn: pyodbc.Connection, usuario: UsuarioActual, id_cliente: int, id_comprobante: int, motivo: str):
    """Anula el comprobante y descuenta sus puntos con un Ajuste; la base rechaza si el saldo no alcanza."""
    return repositorio_comprobantes.anular(conn, id_cliente, id_comprobante, motivo, usuario.id_usuario)


def ajustar_puntos(conn: pyodbc.Connection, id_cliente: int, puntos: int, motivo: str) -> dict[str, int]:
    return {"saldo": repositorio_puntos.ajustar(conn, id_cliente, puntos, motivo)}


def activar(
    conn: pyodbc.Connection, usuario: UsuarioActual, id_cliente: int, datos: ActivacionEntrada
) -> dict[str, Any]:
    repositorio_clientes.activar(conn, id_cliente, cifrar_contrasena(datos.password))
    return servicio_clientes.obtener_perfil(conn, usuario, id_cliente)
