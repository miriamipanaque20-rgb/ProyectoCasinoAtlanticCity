"""Enmascaramiento de datos sensibles (RNF02, Anexo 6.6).

Solo el Administrador ve completos el DNI y el teléfono de los clientes; los demás
empleados ven los últimos 4 caracteres. Todo service que devuelva datos de clientes
a empleados debe pasar por `datos_cliente_para`.
"""

from typing import Any

from aplicacion.nucleo.sesion import UsuarioActual

CAMPOS_SENSIBLES = ("dni", "telefono", "dni_referente", "dni_cliente")


def enmascarar(valor: str | None) -> str | None:
    if valor is None:
        return None
    valor = str(valor)
    if len(valor) <= 4:
        return "*" * len(valor)
    return "****" + valor[-4:]


def datos_cliente_para(usuario: UsuarioActual, fila: dict[str, Any]) -> dict[str, Any]:
    """Devuelve una copia de la fila con los campos sensibles enmascarados si el usuario no es Administrador."""
    if usuario.es_admin:
        return dict(fila)
    return {k: (enmascarar(v) if k in CAMPOS_SENSIBLES else v) for k, v in fila.items()}
