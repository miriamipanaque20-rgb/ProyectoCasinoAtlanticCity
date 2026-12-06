"""Tarea diaria: recálculo automático de segmentos una vez al día."""

import pytest
from fastapi.testclient import TestClient

from aplicacion.nucleo import tareas_programadas
from aplicacion.nucleo.configuracion import obtener_configuracion
from aplicacion.principal import crear_aplicacion
from aplicacion.repositorios import promociones as repositorio_promociones
from aplicacion.repositorios import segmentacion as repositorio_segmentacion


class ConexionFalsa:
    cerrada = False

    def close(self) -> None:
        self.cerrada = True


@pytest.fixture
def entorno(monkeypatch):
    estado = {"automatica_hoy": False, "llamadas": [], "conexion": ConexionFalsa()}
    monkeypatch.setattr(tareas_programadas.base_datos, "conectar", lambda: estado["conexion"])
    monkeypatch.setattr(
        repositorio_segmentacion, "ultima_ejecucion", lambda _c: {"automatica_hoy": estado["automatica_hoy"]}
    )

    def recalcular(_c, origen, id_usuario):
        estado["llamadas"].append(("recalcular", origen, id_usuario))
        return {"id_ejecucion": 1, "clientes_evaluados": 2, "cambios": 0}

    def actualizar_estados(_c):
        estado["llamadas"].append(("estados",))
        return {"activadas": 1, "finalizadas": 0, "agotadas": 0, "avisos": 3}

    monkeypatch.setattr(repositorio_segmentacion, "recalcular", recalcular)
    monkeypatch.setattr(repositorio_promociones, "actualizar_estados", actualizar_estados)
    return estado


def test_recalcula_si_hoy_no_hubo_recalculo_automatico(entorno):
    resultado = tareas_programadas.ejecutar_tareas_del_dia()
    assert entorno["llamadas"] == [("recalcular", "Automatico", None), ("estados",)]
    assert resultado["estados"]["avisos"] == 3
    assert entorno["conexion"].cerrada


def test_no_recalcula_dos_veces_el_mismo_dia(entorno):
    entorno["automatica_hoy"] = True
    tareas_programadas.ejecutar_tareas_del_dia()
    assert entorno["llamadas"] == [("estados",)]


def test_un_error_no_detiene_la_aplicacion(entorno, monkeypatch):
    def fallar(_c):
        raise RuntimeError("base caída")

    monkeypatch.setattr(repositorio_promociones, "actualizar_estados", fallar)
    resultado = tareas_programadas.ejecutar_tareas_del_dia()
    assert resultado == {"error": "base caída"} and entorno["conexion"].cerrada


def test_sin_conexion_no_lanza(monkeypatch):
    def sin_base():
        raise ConnectionError("sin red")

    monkeypatch.setattr(tareas_programadas.base_datos, "conectar", sin_base)
    assert tareas_programadas.ejecutar_tareas_del_dia() == {"error": "sin red"}


def test_la_aplicacion_ejecuta_la_tarea_al_arrancar(monkeypatch):
    vueltas = []
    monkeypatch.setattr(tareas_programadas, "ejecutar_tareas_del_dia", lambda: vueltas.append(1) or {})
    monkeypatch.setenv("TAREAS_PROGRAMADAS", "true")
    obtener_configuracion.cache_clear()
    try:
        with TestClient(crear_aplicacion()) as http:
            for _ in range(50):
                if vueltas:
                    break
                http.get("/api/v1/health")
        assert vueltas, "la tarea diaria debe ejecutarse al iniciar la aplicación"
    finally:
        obtener_configuracion.cache_clear()
