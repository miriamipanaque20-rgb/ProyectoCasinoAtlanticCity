"""Atención de casos."""

from pathlib import Path
from typing import Any

import pyodbc
from fastapi import UploadFile

from aplicacion.esquemas.comun import Pagina
from aplicacion.nucleo.errores import ErrorNegocio
from aplicacion.nucleo.sesion import UsuarioActual
from aplicacion.repositorios import casos as repo
from aplicacion.servicios import archivos
from aplicacion.servicios.paginacion import paginar
from aplicacion.servicios.privacidad import datos_cliente_para

RECIENTES = 5


def _no_encontrado() -> ErrorNegocio:
    return ErrorNegocio(50308, "Caso no encontrado", 404)


async def registrar(
    conn: pyodbc.Connection,
    *,
    id_cliente: int,
    tipo: str,
    id_categoria: int,
    asunto: str,
    descripcion: str,
    adjuntos: list[UploadFile],
) -> dict[str, Any]:
    validados = await archivos.validar(adjuntos)
    adjuntos_json, escritos = archivos.guardar(validados)
    try:
        return repo.registrar(
            conn,
            id_cliente=id_cliente,
            tipo=tipo,
            id_categoria=id_categoria,
            asunto=asunto,
            descripcion=descripcion,
            adjuntos_json=adjuntos_json,
        )
    except Exception:
        archivos.borrar(escritos)  # el caso no se registró: no se dejan archivos huérfanos
        raise


def _detalle_completo(conn: pyodbc.Connection, fila: dict[str, Any]) -> dict[str, Any]:
    return {
        **fila,
        "historial": repo.obtener_historial(conn, fila["id_incidencia"]),
        "adjuntos": repo.listar_adjuntos(conn, fila["id_incidencia"]),
    }


# ------------------------------------------------------------------ cliente


def mis_casos(conn: pyodbc.Connection, id_cliente: int, pagina: int, tamano: int) -> Pagina[dict]:
    return paginar(repo.listar_por_cliente(conn, id_cliente, pagina, tamano), pagina, tamano)


def mi_caso(conn: pyodbc.Connection, id_cliente: int, id_incidencia: int) -> dict[str, Any]:
    fila = repo.obtener_detalle(conn, id_incidencia, id_cliente)  # un caso ajeno se comporta como inexistente
    if not fila:
        raise _no_encontrado()
    return _detalle_completo(conn, fila)


# ------------------------------------------------------------------ Servicio al Cliente


def bandeja(conn: pyodbc.Connection, **filtros: Any) -> Pagina[dict]:
    return paginar(repo.listar(conn, **filtros), filtros.get("pagina", 1), filtros.get("tamano", 20))


def casos_de_cliente(conn: pyodbc.Connection, id_cliente: int, pagina: int, tamano: int) -> Pagina[dict]:
    return mis_casos(conn, id_cliente, pagina, tamano)


def detalle(conn: pyodbc.Connection, usuario: UsuarioActual, id_incidencia: int) -> dict[str, Any]:
    fila = repo.obtener_detalle(conn, id_incidencia)
    if not fila:
        raise _no_encontrado()
    return _detalle_completo(conn, datos_cliente_para(usuario, fila))


def cambiar_estado(
    conn: pyodbc.Connection,
    usuario: UsuarioActual,
    id_incidencia: int,
    *,
    estado: str,
    respuesta: str | None,
    comentario: str | None,
) -> dict[str, Any]:
    # El empleado que cambia el estado queda como responsable; el Administrador no es empleado
    repo.cambiar_estado(
        conn,
        id_incidencia,
        estado_nuevo=estado,
        id_empleado=usuario.id_empleado,
        respuesta=respuesta,
        comentario=comentario,
    )
    return detalle(conn, usuario, id_incidencia)


def comentar_como_empleado(
    conn: pyodbc.Connection, usuario: UsuarioActual, id_incidencia: int, comentario: str
) -> dict[str, Any]:
    """Servicio al Cliente o el Administrador comentan; la base avisa al cliente."""
    repo.comentar(conn, id_incidencia, comentario, id_empleado=usuario.id_empleado)
    return detalle(conn, usuario, id_incidencia)


def comentar_como_cliente(conn: pyodbc.Connection, id_cliente: int, id_incidencia: int, comentario: str) -> dict:
    repo.comentar(conn, id_incidencia, comentario, id_cliente=id_cliente)
    return mi_caso(conn, id_cliente, id_incidencia)


def reabrir(conn: pyodbc.Connection, id_cliente: int, id_incidencia: int, motivo: str) -> dict[str, Any]:
    """Solo casos resueltos del propio cliente, hasta 15 días después del cierre (lo valida la base)."""
    repo.reabrir(conn, id_incidencia, id_cliente, motivo)
    return mi_caso(conn, id_cliente, id_incidencia)


def resumen(conn: pyodbc.Connection) -> dict[str, Any]:
    indicadores = repo.obtener_resumen(conn)
    recientes = repo.listar(conn, pagina=1, tamano=RECIENTES)
    return {
        "casos_abiertos": indicadores.get("casos_abiertos", 0),
        "resueltos_mes": indicadores.get("resueltos_mes", 0),
        "horas_promedio": float(indicadores["horas_promedio"])
        if indicadores.get("horas_promedio") is not None
        else None,
        "recientes": [{k: v for k, v in f.items() if k != "total"} for f in recientes],
    }


# ------------------------------------------------------------------ adjuntos


def archivo_adjunto(conn: pyodbc.Connection, usuario: UsuarioActual, id_adjunto: int) -> tuple[Path, str, str]:
    """Devuelve (ruta, nombre original, tipo MIME) si el usuario puede descargar el adjunto."""
    fila = repo.obtener_adjunto(conn, id_adjunto)
    permitido = fila is not None and (
        usuario.es_servicio_cliente or (usuario.rol == "Cliente" and usuario.id_cliente == fila["id_cliente"])
    )
    ruta = archivos.ruta_segura(fila["ruta_url"]) if permitido else None
    if ruta is None:
        # Sin permiso, inexistente o sin archivo en disco: para el usuario, el adjunto no existe
        raise ErrorNegocio(0, "Adjunto no encontrado", 404)
    return ruta, fila["nombre_archivo"], archivos.TIPOS_MIME[fila["tipo_archivo"]]
