"""Contraseñas (bcrypt) y sesión (JWT HS256), según el RNF04."""

import logging
import secrets
from datetime import UTC, datetime, timedelta
from typing import Any

import bcrypt
import jwt

from aplicacion.nucleo.configuracion import obtener_configuracion

COSTO_BCRYPT = 12
ALGORITMO = "HS256"
_log = logging.getLogger(__name__)
_clave_desarrollo = secrets.token_urlsafe(48)
# Hash de una contraseña aleatoria: se compara cuando el usuario no existe para que
# el tiempo de respuesta no revele qué correos o códigos están registrados.
_HASH_FICTICIO = bcrypt.hashpw(secrets.token_bytes(16), bcrypt.gensalt(rounds=COSTO_BCRYPT))


class TokenInvalido(Exception):
    pass


class TokenExpirado(TokenInvalido):
    pass


def _clave() -> str:
    clave = obtener_configuracion().SECRET_KEY
    if not clave:
        _log.warning("SECRET_KEY vacía: se usa una clave temporal; las sesiones se pierden al reiniciar.")
        return _clave_desarrollo
    return clave


def cifrar_contrasena(password: str) -> str:
    return bcrypt.hashpw(password.encode("utf-8"), bcrypt.gensalt(rounds=COSTO_BCRYPT)).decode("ascii")


def verificar_contrasena(password: str, hash_guardado: str | None) -> bool:
    if not hash_guardado:
        bcrypt.checkpw(password.encode("utf-8"), _HASH_FICTICIO)
        return False
    try:
        return bcrypt.checkpw(password.encode("utf-8"), hash_guardado.encode("ascii"))
    except ValueError:  # hash con formato inválido en la base
        return False


def crear_token(datos: dict[str, Any]) -> tuple[str, datetime]:
    ahora = datetime.now(UTC)
    expira = ahora + timedelta(minutes=obtener_configuracion().ACCESS_TOKEN_EXPIRE_MINUTES)
    payload = {**datos, "iat": ahora, "exp": expira}
    return jwt.encode(payload, _clave(), algorithm=ALGORITMO), expira


def decodificar_token(token: str) -> dict[str, Any]:
    try:
        return jwt.decode(token, _clave(), algorithms=[ALGORITMO], options={"require": ["exp", "sub"]})
    except jwt.ExpiredSignatureError as exc:
        raise TokenExpirado() from exc
    except jwt.InvalidTokenError as exc:
        raise TokenInvalido() from exc
