"""Códigos de canje: la página Mis códigos y la API de la caja. Usa repositorios simulados."""

from datetime import date, datetime

import pytest

from aplicacion.nucleo.configuracion import obtener_configuracion
from aplicacion.repositorios import canjes as repositorio_canjes
from aplicacion.servicios.sistemas_externos import normalizar_codigo
from pruebas.utilidades import cabecera, error_sql

CLAVE = "clave-de-prueba-de-la-caja"
FILA_CLIENTE = {
    "id_canje": 9,
    "codigo": "AC-7KQ2-M9XD",
    "fecha_canje": datetime(2026, 11, 19, 10, 30),
    "fecha_uso": None,
    "id_promocion": 4,
    "codigo_promocion": "PROMO004",
    "promocion": "Noche de ruleta VIP",
    "descuento": 20,
    "vence": date(2026, 12, 19),
    "estado_codigo": "Disponible",
}
FILA_CAJA = {
    "codigo": "AC-7KQ2-M9XD",
    "fecha_canje": datetime(2026, 11, 19, 10, 30),
    "fecha_uso": None,
    "referencia_uso": None,
    "codigo_promocion": "PROMO004",
    "promocion": "Noche de ruleta VIP",
    "descuento": 20,
    "vence": date(2026, 12, 19),
    "cliente": "Carlos Ramirez Torres",
    "dni": "74125896",
    "estado_codigo": "Disponible",
    "aplica_a": "Restaurante",
    "tope_descuento": 50,
}


@pytest.fixture
def clave(monkeypatch):
    monkeypatch.setattr(obtener_configuracion(), "CLAVE_API_EXTERNA", CLAVE)
    return {"X-API-Key": CLAVE}


@pytest.fixture
def caja(monkeypatch):
    llamadas = []

    def consultar(_c, codigo):
        llamadas.append(("consultar", codigo))
        if codigo != "AC-7KQ2-M9XD":
            raise error_sql("El código de canje no existe", 50708)
        return dict(FILA_CAJA)

    def usar(_c, codigo, referencia):
        llamadas.append(("usar", codigo, referencia))
        return {
            **FILA_CAJA,
            "estado_codigo": "Usado",
            "fecha_uso": datetime(2026, 11, 20, 21),
            "referencia_uso": referencia,
        }

    monkeypatch.setattr(repositorio_canjes, "consultar_codigo", consultar)
    monkeypatch.setattr(repositorio_canjes, "usar_codigo", usar)
    return llamadas


# ---------------------------------------------------------------- Mis códigos
def test_mis_codigos_del_cliente_de_la_sesion(cliente_api, monkeypatch):
    pedidos = []
    monkeypatch.setattr(
        repositorio_canjes, "listar_por_cliente", lambda _c, i: pedidos.append(i) or [dict(FILA_CLIENTE)]
    )
    r = cliente_api.get("/api/v1/mi/canjes", headers=cabecera("cliente"))
    assert r.status_code == 200
    assert r.json()[0]["codigo"] == "AC-7KQ2-M9XD" and r.json()[0]["estado_codigo"] == "Disponible"
    assert pedidos == [1]  # el cliente sale de la sesión, no de la petición


def test_canje_anterior_sin_codigo(cliente_api, monkeypatch):
    fila = {**FILA_CLIENTE, "codigo": None, "estado_codigo": "Usado"}
    monkeypatch.setattr(repositorio_canjes, "listar_por_cliente", lambda _c, _i: [fila])
    assert cliente_api.get("/api/v1/mi/canjes", headers=cabecera("cliente")).json()[0]["codigo"] is None


def test_mis_codigos_solo_para_clientes(cliente_api):
    assert cliente_api.get("/api/v1/mi/canjes", headers=cabecera("servicio")).status_code == 403


# ---------------------------------------------------------------- acceso de la caja
def test_integracion_desactivada_sin_clave_configurada(cliente_api, monkeypatch, caja):
    monkeypatch.setattr(obtener_configuracion(), "CLAVE_API_EXTERNA", "")
    r = cliente_api.get("/api/v1/externo/codigos/AC-7KQ2-M9XD", headers={"X-API-Key": "lo-que-sea"})
    assert r.status_code == 503 and r.json()["detail"] == "La integración externa está desactivada"
    assert caja == []


@pytest.mark.parametrize("cabeceras", [{}, {"X-API-Key": "otra-clave"}])
def test_clave_ausente_o_incorrecta_no_toca_la_base(cliente_api, clave, caja, cabeceras):
    r = cliente_api.get("/api/v1/externo/codigos/AC-7KQ2-M9XD", headers=cabeceras)
    assert r.status_code == 401 and r.json()["detail"] == "Clave de integración inválida"
    assert caja == []


def test_el_token_de_un_usuario_no_sirve_para_la_api_externa(cliente_api, clave, caja):
    r = cliente_api.get("/api/v1/externo/codigos/AC-7KQ2-M9XD", headers=cabecera("admin"))
    assert r.status_code == 401


# ---------------------------------------------------------------- consulta y uso
@pytest.mark.parametrize("texto", ["AC-7KQ2-M9XD", "ac-7kq2-m9xd", "ac7kq2m9xd", " AC 7KQ2 M9XD "])
def test_normalizacion_del_codigo(texto):
    assert normalizar_codigo(texto) == "AC-7KQ2-M9XD"


def test_consulta_con_dni_enmascarado(cliente_api, clave, caja):
    r = cliente_api.get("/api/v1/externo/codigos/ac7kq2m9xd", headers=clave)
    assert r.status_code == 200
    datos = r.json()
    assert datos["codigo"] == "AC-7KQ2-M9XD" and datos["estado_codigo"] == "Disponible"
    assert datos["aplica_a"] == "Restaurante" and datos["tope_descuento"] == 50
    assert datos["descuento"] == 20 and datos["dni"] == "****5896" and datos["cliente"] == "Carlos Ramirez Torres"
    assert caja == [("consultar", "AC-7KQ2-M9XD")]


@pytest.mark.parametrize("codigo", ["AC-ZZZZ-ZZZZ", "no-es-un-codigo"])
def test_codigo_inexistente(cliente_api, clave, caja, codigo):
    r = cliente_api.get(f"/api/v1/externo/codigos/{codigo}", headers=clave)
    assert r.status_code == 404 and r.json()["detail"] == "El código de canje no existe"


def test_uso_exitoso(cliente_api, clave, caja):
    r = cliente_api.post(
        "/api/v1/externo/codigos/AC-7KQ2-M9XD/uso", json={"referencia": " Ticket 000123 "}, headers=clave
    )
    assert r.status_code == 200 and r.json()["estado_codigo"] == "Usado"
    assert caja == [("usar", "AC-7KQ2-M9XD", "Ticket 000123")]


def test_uso_sin_referencia(cliente_api, clave, caja):
    r = cliente_api.post("/api/v1/externo/codigos/AC-7KQ2-M9XD/uso", json={"referencia": "  "}, headers=clave)
    assert r.status_code == 422 and r.json()["detail"] == "Indica la referencia del pago"
    assert caja == []


@pytest.mark.parametrize(
    ("codigo_error", "mensaje", "estado_http"),
    [
        (50709, "Este código ya fue usado", 409),
        (50710, "Este código venció", 409),
        (50708, "El código de canje no existe", 404),
    ],
)
def test_uso_rechazado(cliente_api, clave, monkeypatch, codigo_error, mensaje, estado_http):
    def falla(*_a):
        raise error_sql(mensaje, codigo_error)

    monkeypatch.setattr(repositorio_canjes, "usar_codigo", falla)
    r = cliente_api.post("/api/v1/externo/codigos/AC-7KQ2-M9XD/uso", json={"referencia": "Ticket 1"}, headers=clave)
    assert r.status_code == estado_http and r.json()["detail"] == mensaje
