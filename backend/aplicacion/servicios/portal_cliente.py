"""Portal del cliente: inicio, puntos y promociones.

El cliente ve sus propios datos completos (sin enmascarar).
"""

from datetime import date
from typing import Any

import pyodbc

from aplicacion.esquemas.comun import Pagina
from aplicacion.nucleo.errores import ErrorNegocio
from aplicacion.repositorios import (
    canjes as repositorio_canjes,
)
from aplicacion.repositorios import (
    clientes as repositorio_clientes,
)
from aplicacion.repositorios import (
    notificaciones as repositorio_notificaciones,
)
from aplicacion.repositorios import (
    promociones as repositorio_promociones,
)
from aplicacion.repositorios import (
    puntos as repositorio_puntos,
)
from aplicacion.servicios.paginacion import paginar

ULTIMOS_MOVIMIENTOS = 5


def _perfil(conn: pyodbc.Connection, id_cliente: int) -> dict[str, Any]:
    perfil = repositorio_clientes.obtener_perfil(conn, id_cliente)
    if not perfil:
        raise ErrorNegocio(50104, "Cliente no encontrado", 404)
    return perfil


def inicio(conn: pyodbc.Connection, id_cliente: int) -> dict[str, Any]:
    perfil = _perfil(conn, id_cliente)
    movimientos = repositorio_puntos.listar_movimientos(conn, id_cliente, pagina=1, tamano=ULTIMOS_MOVIMIENTOS)
    return {
        "perfil": perfil,
        "ultimos_movimientos": [{k: v for k, v in m.items() if k != "total"} for m in movimientos],
        "promociones": repositorio_promociones.listar_disponibles(conn, id_cliente),
    }


def movimientos(
    conn: pyodbc.Connection,
    id_cliente: int,
    *,
    desde: date | None,
    hasta: date | None,
    tipo: str | None,
    concepto: str | None,
    pagina: int,
    tamano: int,
) -> Pagina[dict]:
    if desde and hasta and desde > hasta:
        raise ErrorNegocio(0, "La fecha inicial no puede ser posterior a la fecha final", 422)
    filas = repositorio_puntos.listar_movimientos(
        conn, id_cliente, desde=desde, hasta=hasta, tipo=tipo, concepto=concepto, pagina=pagina, tamano=tamano
    )
    return paginar(filas, pagina, tamano)


def promociones(conn: pyodbc.Connection, id_cliente: int) -> list[dict[str, Any]]:
    return repositorio_promociones.listar_disponibles(conn, id_cliente)


def canjear(conn: pyodbc.Connection, id_cliente: int, id_promocion: int) -> dict[str, Any]:
    """Canje desde el portal. Las reglas las aplica usp_Canjes_Registrar."""
    return repositorio_canjes.registrar(conn, id_cliente, id_promocion)


def avisos(conn: pyodbc.Connection, id_usuario: int, pagina: int, tamano: int) -> Pagina[dict]:
    return paginar(repositorio_notificaciones.listar(conn, id_usuario, pagina, tamano), pagina, tamano)


def avisos_no_leidos(conn: pyodbc.Connection, id_usuario: int) -> dict[str, int]:
    return {"no_leidas": repositorio_notificaciones.contar_no_leidas(conn, id_usuario)}


def marcar_avisos_leidos(conn: pyodbc.Connection, id_usuario: int, ids: list[int] | None) -> dict[str, int]:
    return {"marcadas": repositorio_notificaciones.marcar_leidas(conn, id_usuario, ids)}


def mis_canjes(conn: pyodbc.Connection, id_cliente: int) -> list[dict[str, Any]]:
    """Códigos de canje del cliente con su estado."""
    return repositorio_canjes.listar_por_cliente(conn, id_cliente)


def actualizar_datos(conn: pyodbc.Connection, id_cliente: int, telefono: str, correo: str) -> dict[str, Any]:
    """El cliente cambia su teléfono y su correo; nombres y apellidos se conservan."""
    perfil = repositorio_clientes.obtener_perfil(conn, id_cliente)
    if not perfil:
        raise ErrorNegocio(50104, "Cliente no encontrado", 404)
    repositorio_clientes.actualizar(
        conn, id_cliente, nombres=perfil["nombres"], apellidos=perfil["apellidos"], telefono=telefono, correo=correo
    )
    return repositorio_clientes.obtener_perfil(conn, id_cliente) or perfil


def aceptar_consentimiento(conn: pyodbc.Connection, id_cliente: int) -> None:
    repositorio_clientes.registrar_consentimiento(conn, id_cliente)
