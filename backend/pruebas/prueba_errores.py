"""Traducción de los errores de SQL Server y de validación a respuestas HTTP."""

import asyncio
import json

import pyodbc
import pytest

from aplicacion.nucleo.errores import desde_pyodbc, estado_http_para, manejar_error_pyodbc


def _error_sql(mensaje: str, codigo: int) -> pyodbc.ProgrammingError:
    """Reproduce el formato real con que pyodbc entrega un THROW de SQL Server."""
    return pyodbc.ProgrammingError(
        "42000", f"[42000] [Microsoft][ODBC Driver 18 for SQL Server][SQL Server]{mensaje} ({codigo}) (SQLExecDirectW)"
    )


@pytest.mark.parametrize(
    ("codigo", "estado"),
    [
        (50101, 409),  # DNI repetido
        (50102, 409),  # correo repetido
        (50103, 422),  # referente inexistente
        (50104, 404),  # cliente no encontrado
        (50201, 404),  # cliente de la visita no encontrado
        (50202, 422),  # juego inexistente (dato del formulario)
        (50301, 404),  # cliente del caso no encontrado
        (50303, 422),  # categoría inexistente (dato del formulario)
        (50308, 404),  # caso no encontrado
        (50309, 409),  # caso ya resuelto
        (50310, 422),  # transición no permitida
        (50311, 422),  # solución obligatoria
        (50402, 422),  # más de 3 adjuntos
        (50403, 422),  # formato no permitido
    ],
)
def test_cada_rango_tiene_su_estado_http(codigo, estado):
    assert estado_http_para(codigo) == estado


def test_extrae_codigo_y_mensaje_con_acentos():
    error = desde_pyodbc(_error_sql("El caso ya está resuelto y no puede cambiar de estado", 50309))
    assert error is not None
    assert error.codigo == 50309
    assert error.mensaje == "El caso ya está resuelto y no puede cambiar de estado"
    assert error.estado_http == 409


def test_error_tecnico_no_es_de_negocio():
    tecnico = pyodbc.OperationalError("08001", "[08001] [Microsoft][ODBC Driver 18]Login timeout expired")
    assert desde_pyodbc(tecnico) is None


def test_respuesta_de_error_de_negocio():
    respuesta = asyncio.run(manejar_error_pyodbc(None, _error_sql("Ya existe un cliente con ese DNI", 50101)))
    assert respuesta.status_code == 409
    assert json.loads(respuesta.body) == {"detail": "Ya existe un cliente con ese DNI", "codigo": 50101}


def test_respuesta_de_error_tecnico_no_expone_detalles():
    tecnico = pyodbc.OperationalError("08001", "[08001] Login failed for user 'sa'")
    respuesta = asyncio.run(manejar_error_pyodbc(None, tecnico))
    assert respuesta.status_code == 503
    assert "sa" not in respuesta.body.decode()
