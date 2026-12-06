import os

import pytest
from fastapi.testclient import TestClient

# Configuración fija para las pruebas (no depende del .env local)
os.environ.setdefault("SECRET_KEY", "clave-solo-para-pruebas-0123456789abcdef")
os.environ.setdefault("ENV", "dev")
os.environ.setdefault("TAREAS_PROGRAMADAS", "false")

from aplicacion.nucleo.base_datos import obtener_conexion  # noqa: E402
from aplicacion.principal import app  # noqa: E402
from aplicacion.repositorios import auditoria as repositorio_auditoria  # noqa: E402
from aplicacion.repositorios import autenticacion as repositorio_autenticacion
from pruebas.utilidades import estados_activos  # noqa: E402


@pytest.fixture
def cliente_api(monkeypatch):
    """Cliente HTTP sin base de datos real: los repositorios se simulan en cada prueba.

    Por defecto todos los perfiles de pruebas/utilidades.py están activos, los intentos de ingreso no
    bloquean y la bitácora se guarda en `cliente_api.auditoria` (lista de dicts) para poder revisarla.
    """
    monkeypatch.setattr(repositorio_autenticacion, "obtener_estado_usuario", estados_activos)
    monkeypatch.setattr(repositorio_autenticacion, "registrar_intento", lambda _c, _u, _ok: {"bloqueada": False})
    bitacora: list[dict] = []
    monkeypatch.setattr(repositorio_auditoria, "registrar", lambda _c, **datos: bitacora.append(datos))
    app.dependency_overrides[obtener_conexion] = lambda: object()
    with TestClient(app) as c:
        c.auditoria = bitacora  # type: ignore[attr-defined]
        yield c
    app.dependency_overrides.clear()
