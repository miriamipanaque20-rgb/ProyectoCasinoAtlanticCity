"""Tarea diaria del backend: LocalDB/Express no tiene SQL Agent.

Cada hora (y al arrancar):
  1. Si hoy no hubo recálculo automático de segmentos, lo ejecuta (Anexo 6.1).
  2. Aplica las transiciones de las promociones (Activa, Finalizada, Agotada) y sus avisos.
Ambas operaciones son idempotentes, así que repetirlas no duplica cambios ni avisos.
Se desactiva con TAREAS_PROGRAMADAS=false.
"""

import asyncio
import logging
from typing import Any

from aplicacion.nucleo import base_datos
from aplicacion.nucleo.configuracion import obtener_configuracion
from aplicacion.repositorios import promociones as repositorio_promociones
from aplicacion.repositorios import segmentacion as repositorio_segmentacion

_log = logging.getLogger("atlantic.tareas")


def ejecutar_tareas_del_dia() -> dict[str, Any]:
    """Ejecuta una vuelta de la tarea. Nunca lanza excepciones: los errores se registran en el log."""
    try:
        conn = base_datos.conectar()
    except Exception as exc:  # noqa: BLE001 - la tarea no debe detener la aplicación
        _log.exception("Tarea diaria: no se pudo conectar a la base de datos")
        return {"error": str(exc)}
    try:
        recalculo = None
        if not repositorio_segmentacion.ultima_ejecucion(conn).get("automatica_hoy"):
            recalculo = repositorio_segmentacion.recalcular(conn, "Automatico", None)
            _log.info("Segmentación automática: %s", recalculo)
        estados = repositorio_promociones.actualizar_estados(conn)
        if any(estados.get(k) for k in ("activadas", "finalizadas", "agotadas")):
            _log.info("Estados de promociones: %s", estados)
        return {"recalculo": recalculo, "estados": estados}
    except Exception as exc:  # noqa: BLE001
        _log.exception("Tarea diaria con error; se reintentará en la próxima vuelta")
        return {"error": str(exc)}
    finally:
        conn.close()


async def bucle_tareas() -> None:
    intervalo = obtener_configuracion().INTERVALO_TAREAS_SEGUNDOS
    while True:
        await asyncio.to_thread(ejecutar_tareas_del_dia)
        await asyncio.sleep(intervalo)
