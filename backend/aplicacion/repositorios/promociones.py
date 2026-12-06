import json
from datetime import date
from decimal import Decimal
from typing import Any

import pyodbc

from aplicacion.nucleo.base_datos import ejecutar, ejecutar_uno


def listar_disponibles(conn: pyodbc.Connection, id_cliente: int) -> list[dict[str, Any]]:
    return ejecutar(conn, "dbo.usp_Promociones_ListarDisponibles", id_cliente=id_cliente)


def _datos(
    codigo: str,
    nombre: str,
    descripcion: str,
    descuento: Decimal,
    puntos_requeridos: int,
    cupos: int,
    fecha_inicio: date,
    fecha_fin: date,
    segmentos: list[int],
    aplica_a: str = "Todos",
    tope_descuento: Decimal | None = None,
    id_juego: int | None = None,
) -> dict[str, Any]:
    return {
        "codigo": codigo,
        "nombre": nombre,
        "descripcion": descripcion,
        "descuento": descuento,
        "puntos_requeridos": puntos_requeridos,
        "cupos": cupos,
        "fecha_inicio": fecha_inicio,
        "fecha_fin": fecha_fin,
        "segmentos": json.dumps(segmentos),
        "aplica_a": aplica_a,
        "tope_descuento": tope_descuento,
        "id_juego": id_juego,
    }


def crear(conn: pyodbc.Connection, id_empleado: int | None, **datos: Any) -> int:
    fila = ejecutar_uno(conn, "dbo.usp_Promociones_Crear", **_datos(**datos), id_empleado=id_empleado)
    if fila is None:
        raise RuntimeError("usp_Promociones_Crear no devolvió la promoción")
    return int(fila["id_promocion"])


def actualizar(conn: pyodbc.Connection, id_promocion: int, **datos: Any) -> None:
    ejecutar(conn, "dbo.usp_Promociones_Actualizar", id_promocion=id_promocion, **_datos(**datos))


def listar(conn: pyodbc.Connection, estado: str | None, pagina: int, tamano: int) -> list[dict[str, Any]]:
    return ejecutar(conn, "dbo.usp_Promociones_Listar", estado=estado, pagina=pagina, tamano=tamano)


def obtener(conn: pyodbc.Connection, id_promocion: int) -> dict[str, Any] | None:
    return ejecutar_uno(conn, "dbo.usp_Promociones_Obtener", id_promocion=id_promocion)


def aprobar(conn: pyodbc.Connection, id_promocion: int, id_usuario: int) -> dict[str, Any]:
    fila = ejecutar_uno(conn, "dbo.usp_Promociones_Aprobar", id_promocion=id_promocion, id_usuario=id_usuario)
    if fila is None:
        raise RuntimeError("usp_Promociones_Aprobar no devolvió el resultado")
    return fila


def devolver(conn: pyodbc.Connection, id_promocion: int, id_usuario: int, observacion: str) -> None:
    ejecutar(
        conn, "dbo.usp_Promociones_Devolver", id_promocion=id_promocion, id_usuario=id_usuario, observacion=observacion
    )


def actualizar_estados(conn: pyodbc.Connection) -> dict[str, Any]:
    return ejecutar_uno(conn, "dbo.usp_Promociones_ActualizarEstados") or {}


def suspender(conn: pyodbc.Connection, id_promocion: int, id_usuario: int, motivo: str) -> dict[str, Any]:
    fila = ejecutar_uno(
        conn, "dbo.usp_Promociones_Suspender", id_promocion=id_promocion, motivo=motivo, id_usuario=id_usuario
    )
    if fila is None:
        raise RuntimeError("usp_Promociones_Suspender no devolvió el resultado")
    return fila


def reactivar(conn: pyodbc.Connection, id_promocion: int, id_usuario: int) -> dict[str, Any]:
    fila = ejecutar_uno(conn, "dbo.usp_Promociones_Reactivar", id_promocion=id_promocion, id_usuario=id_usuario)
    if fila is None:
        raise RuntimeError("usp_Promociones_Reactivar no devolvió el resultado")
    return fila
