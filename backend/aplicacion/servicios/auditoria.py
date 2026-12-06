"""Bitácora de acciones sensibles (H14).

Se registra después de que la acción terminó bien. Un error al registrar no deshace la acción:
queda en el log del servidor. Nunca se registran contraseñas ni DNI o teléfonos completos.
"""

import logging

import pyodbc

from aplicacion.nucleo.sesion import UsuarioActual
from aplicacion.repositorios import auditoria as repositorio_auditoria

log = logging.getLogger(__name__)

# Acciones con nombre fijo: son los valores del filtro de la bitácora
REGISTRO_CLIENTE = "Registro de cliente"
ACTUALIZACION_CLIENTE = "Actualización de cliente"
CONSULTA_DATOS_SENSIBLES = "Consulta de datos sensibles"
REGISTRO_COMPROBANTE = "Registro de comprobante"
ACTIVACION_CLIENTE = "Activación de cliente"
EXPORTACION_CLIENTES = "Exportación de clientes"
IMPORTACION_CLIENTES = "Importación de clientes"
APROBACION_PROMOCION = "Aprobación de promoción"
DEVOLUCION_PROMOCION = "Devolución de promoción"
USO_CODIGO_CANJE = "Uso de código de canje"
CAMBIO_PASSWORD = "Cambio de contraseña"
RESTABLECIMIENTO_PASSWORD = "Restablecimiento de contraseña"
REGISTRO_EMPLEADO = "Registro de empleado"
BLOQUEO_USUARIO = "Bloqueo de acceso"
DESBLOQUEO_USUARIO = "Desbloqueo de acceso"
BLOQUEO_POR_INTENTOS = "Bloqueo por intentos fallidos"
CONSENTIMIENTO = "Consentimiento de datos personales"
ANULACION_COMPROBANTE = "Anulación de comprobante"
AJUSTE_PUNTOS = "Ajuste de puntos"
SUSPENSION_PROMOCION = "Suspensión de promoción"
REACTIVACION_PROMOCION = "Reactivación de promoción"
IMPORTACION_COMPROBANTES = "Importación de comprobantes"
DESCARGA_REPORTE = "Descarga de reporte"

ACCIONES = [
    REGISTRO_CLIENTE,
    ACTUALIZACION_CLIENTE,
    CONSULTA_DATOS_SENSIBLES,
    REGISTRO_COMPROBANTE,
    ACTIVACION_CLIENTE,
    EXPORTACION_CLIENTES,
    IMPORTACION_CLIENTES,
    APROBACION_PROMOCION,
    DEVOLUCION_PROMOCION,
    USO_CODIGO_CANJE,
    CAMBIO_PASSWORD,
    RESTABLECIMIENTO_PASSWORD,
    REGISTRO_EMPLEADO,
    BLOQUEO_USUARIO,
    DESBLOQUEO_USUARIO,
    BLOQUEO_POR_INTENTOS,
    CONSENTIMIENTO,
    ANULACION_COMPROBANTE,
    AJUSTE_PUNTOS,
    SUSPENSION_PROMOCION,
    REACTIVACION_PROMOCION,
    IMPORTACION_COMPROBANTES,
    DESCARGA_REPORTE,
]


def registrar(
    conn: pyodbc.Connection,
    usuario: UsuarioActual | None,
    accion: str,
    entidad: str | None = None,
    id_entidad: object = None,
    detalle: str | None = None,
    actor: str | None = None,
) -> None:
    try:
        repositorio_auditoria.registrar(
            conn,
            id_usuario=usuario.id_usuario if usuario else None,
            actor=actor or (usuario.descripcion if usuario else "Sistema"),
            accion=accion,
            entidad=entidad,
            id_entidad=None if id_entidad is None else str(id_entidad),
            detalle=detalle,
        )
    except Exception:  # noqa: BLE001 - la bitácora nunca debe deshacer una acción ya hecha
        log.exception("No se pudo registrar en la bitácora: %s", accion)
