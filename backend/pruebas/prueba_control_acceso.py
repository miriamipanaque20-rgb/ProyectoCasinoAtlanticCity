"""Permisos por perfil: qué usuario puede entrar a cada grupo de rutas."""

from datetime import UTC, datetime, timedelta

import jwt
import pytest
from fastapi import APIRouter, Depends
from fastapi.testclient import TestClient

from aplicacion.nucleo import seguridad
from aplicacion.nucleo.base_datos import obtener_conexion
from aplicacion.principal import crear_aplicacion
from aplicacion.repositorios import autenticacion as repositorio_autenticacion
from aplicacion.rutas import dependencias
from aplicacion.servicios.privacidad import datos_cliente_para, enmascarar
from pruebas.utilidades import cabecera, estados_activos

rutas = APIRouter()


@rutas.get("/prueba/cliente")
def solo_cliente(u: dependencias.UsuarioActual = Depends(dependencias.requiere_cliente)):
    return {"id_cliente": u.id_cliente}


@rutas.get("/prueba/servicio")
def solo_servicio(u: dependencias.UsuarioActual = Depends(dependencias.requiere_servicio_cliente)):
    return {"rol": u.rol}


@rutas.get("/prueba/admin")
def solo_admin(u: dependencias.UsuarioActual = Depends(dependencias.requiere_admin)):
    return {"rol": u.rol}


@pytest.fixture
def app_prueba(monkeypatch):
    monkeypatch.setattr(repositorio_autenticacion, "obtener_estado_usuario", estados_activos)
    app = crear_aplicacion()
    app.include_router(rutas)
    app.dependency_overrides[obtener_conexion] = lambda: object()
    return TestClient(app)


def test_peticion_sin_sesion(app_prueba):
    r = app_prueba.get("/prueba/servicio")
    assert r.status_code == 401 and r.json()["detail"] == "Debe iniciar sesión"


def test_token_alterado(app_prueba):
    r = app_prueba.get("/prueba/servicio", headers={"Authorization": "Bearer abc.def.ghi"})
    assert r.status_code == 401


def test_sesion_expirada(app_prueba):
    vencido = jwt.encode(
        {"sub": "2", "rol": "Cliente", "id_cliente": 1, "exp": datetime.now(UTC) - timedelta(minutes=1)},
        seguridad._clave(),
        algorithm=seguridad.ALGORITMO,
    )
    r = app_prueba.get("/prueba/cliente", headers={"Authorization": f"Bearer {vencido}"})
    assert r.status_code == 401 and "expiró" in r.json()["detail"]


def test_usuario_que_paso_a_inactivo_pierde_el_acceso(app_prueba, monkeypatch):
    monkeypatch.setattr(
        repositorio_autenticacion,
        "obtener_estado_usuario",
        lambda _c, i: {"id_usuario": i, "estado": "Inactivo", "rol": "Cliente"},
    )
    assert app_prueba.get("/prueba/cliente", headers=cabecera("cliente")).status_code == 401


def test_cliente_accede_a_lo_suyo(app_prueba):
    r = app_prueba.get("/prueba/cliente", headers=cabecera("cliente"))
    assert r.status_code == 200 and r.json() == {"id_cliente": 1}


def test_cliente_no_usa_funciones_de_empleados(app_prueba):
    r = app_prueba.get("/prueba/servicio", headers=cabecera("cliente"))
    assert r.status_code == 403 and r.json()["detail"] == "No tiene permisos para esta operación"


def test_empleado_de_servicio_al_cliente(app_prueba):
    assert app_prueba.get("/prueba/servicio", headers=cabecera("servicio")).status_code == 200


def test_empleado_de_marketing_no_ve_clientes(app_prueba):
    assert app_prueba.get("/prueba/servicio", headers=cabecera("marketing")).status_code == 403


def test_empleado_no_usa_funciones_de_cliente(app_prueba):
    assert app_prueba.get("/prueba/cliente", headers=cabecera("servicio")).status_code == 403


def test_administrador_accede_a_todo(app_prueba):
    assert app_prueba.get("/prueba/servicio", headers=cabecera("admin")).status_code == 200
    assert app_prueba.get("/prueba/admin", headers=cabecera("admin")).status_code == 200
    assert app_prueba.get("/prueba/admin", headers=cabecera("servicio")).status_code == 403


FILA = {"id_cliente": 1, "dni": "74125896", "telefono": "987654321", "nombres": "Carlos"}


def test_servicio_al_cliente_ve_dni_y_telefono_enmascarados():
    servicio = dependencias.UsuarioActual(id_usuario=5, rol="Empleado", gerencia="Servicio al Cliente")
    visto = datos_cliente_para(servicio, FILA)
    assert visto["dni"] == "****5896" and visto["telefono"] == "****4321" and visto["nombres"] == "Carlos"
    assert FILA["dni"] == "74125896"  # no modifica la fila original


def test_administrador_ve_los_datos_completos():
    admin = dependencias.UsuarioActual(id_usuario=1, rol="Administrador")
    assert datos_cliente_para(admin, FILA)["dni"] == "74125896"


def test_enmascarar_valores_cortos_y_nulos():
    assert enmascarar(None) is None
    assert enmascarar("123") == "***"
