from typing import Any

import pyodbc

from aplicacion.nucleo.base_datos import ejecutar, ejecutar_uno


def registrar(
    conn: pyodbc.Connection,
    *,
    id_cliente: int,
    tipo: str,
    id_categoria: int,
    asunto: str,
    descripcion: str,
    adjuntos_json: str | None,
) -> dict[str, Any]:
    fila = ejecutar_uno(
        conn,
        "dbo.usp_Incidencias_Registrar",
        id_cliente=id_cliente,
        tipo=tipo,
        id_categoria=id_categoria,
        asunto=asunto,
        descripcion=descripcion,
        adjuntos=adjuntos_json,
    )
    if fila is None:
        raise RuntimeError("usp_Incidencias_Registrar no devolvió el caso registrado")
    return fila


def cambiar_estado(
    conn: pyodbc.Connection,
    id_incidencia: int,
    *,
    estado_nuevo: str,
    id_empleado: int | None,
    respuesta: str | None,
    comentario: str | None,
) -> None:
    ejecutar(
        conn,
        "dbo.usp_Incidencias_CambiarEstado",
        id_incidencia=id_incidencia,
        estado_nuevo=estado_nuevo,
        id_empleado=id_empleado,
        respuesta=respuesta,
        comentario=comentario,
    )


def comentar(
    conn: pyodbc.Connection,
    id_incidencia: int,
    comentario: str,
    *,
    id_cliente: int | None = None,
    id_empleado: int | None = None,
) -> None:
    ejecutar(
        conn,
        "dbo.usp_Incidencias_Comentar",
        id_incidencia=id_incidencia,
        comentario=comentario,
        id_cliente=id_cliente,
        id_empleado=id_empleado,
    )


def reabrir(conn: pyodbc.Connection, id_incidencia: int, id_cliente: int, motivo: str) -> None:
    ejecutar(conn, "dbo.usp_Incidencias_Reabrir", id_incidencia=id_incidencia, id_cliente=id_cliente, motivo=motivo)


def listar(
    conn: pyodbc.Connection,
    *,
    estado: str | None = None,
    tipo: str | None = None,
    id_categoria: int | None = None,
    texto: str | None = None,
    pagina: int = 1,
    tamano: int = 20,
) -> list[dict[str, Any]]:
    return ejecutar(
        conn,
        "dbo.usp_Incidencias_Listar",
        estado=estado,
        tipo=tipo,
        id_categoria=id_categoria,
        texto=texto,
        pagina=pagina,
        tamano=tamano,
    )


def listar_por_cliente(conn: pyodbc.Connection, id_cliente: int, pagina: int, tamano: int) -> list[dict[str, Any]]:
    return ejecutar(conn, "dbo.usp_Incidencias_ListarPorCliente", id_cliente=id_cliente, pagina=pagina, tamano=tamano)


def obtener_detalle(conn: pyodbc.Connection, id_incidencia: int, id_cliente: int | None = None) -> dict | None:
    return ejecutar_uno(conn, "dbo.usp_Incidencias_ObtenerDetalle", id_incidencia=id_incidencia, id_cliente=id_cliente)


def obtener_historial(conn: pyodbc.Connection, id_incidencia: int) -> list[dict[str, Any]]:
    return ejecutar(conn, "dbo.usp_Incidencias_ObtenerHistorial", id_incidencia=id_incidencia)


def obtener_resumen(conn: pyodbc.Connection) -> dict[str, Any]:
    return ejecutar_uno(conn, "dbo.usp_Incidencias_ObtenerResumen") or {}


def listar_adjuntos(conn: pyodbc.Connection, id_incidencia: int) -> list[dict[str, Any]]:
    return ejecutar(conn, "dbo.usp_Adjuntos_ListarPorIncidencia", id_incidencia=id_incidencia)


def obtener_adjunto(conn: pyodbc.Connection, id_adjunto: int) -> dict[str, Any] | None:
    return ejecutar_uno(conn, "dbo.usp_Adjuntos_Obtener", id_adjunto=id_adjunto)
