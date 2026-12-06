"""Canje de promociones, promociones ya canjeadas y avisos al cliente."""

from datetime import date, datetime

import pytest

from aplicacion.repositorios import canjes as repositorio_canjes
from aplicacion.repositorios import notificaciones as repositorio_notificaciones
from aplicacion.repositorios import promociones as repositorio_promociones
from pruebas.utilidades import cabecera, error_sql

PROMO = {
    "id_promocion": 4,
    "codigo": "PROMO004",
    "nombre": "Noche de ruleta VIP",
    "descripcion": "Mesa reservada",
    "descuento": 20.0,
    "puntos_requeridos": 300,
    "fecha_inicio": date(2026, 11, 19),
    "fecha_fin": date(2026, 12, 19),
    "cupos_disponibles": 49,
    "puntos_faltantes": 0,
    "ya_canjeada": True,
}
AVISO = {
    "id_notificacion": 5,
    "mensaje": "Tienes una nueva promoción: Noche de ruleta VIP",
    "fecha": datetime(2026, 11, 19, 10),
    "estado": "No leida",
    "id_promocion": 4,
    "total": 1,
}


@pytest.fixture
def repos(monkeypatch):
    estado = {"llamadas": [], "error": None}

    def registrar(_c, id_cliente, id_promocion):
        estado["llamadas"].append(("canje", id_cliente, id_promocion))
        if estado["error"]:
            raise estado["error"]
        return {
            "id_canje": 9,
            "saldo": 370,
            "cupos_disponibles": 48,
            "estado_promocion": "Activa",
            "codigo": "AC-7KQ2-M9XD",
            "descuento": 20,
            "vence": "2026-12-19",
        }

    def marcar(_c, id_usuario, ids):
        estado["llamadas"].append(("marcar", id_usuario, ids))
        return 1

    monkeypatch.setattr(repositorio_canjes, "registrar", registrar)
    monkeypatch.setattr(repositorio_promociones, "listar_disponibles", lambda _c, i: [dict(PROMO)])
    monkeypatch.setattr(repositorio_notificaciones, "listar", lambda _c, u, p, t: [dict(AVISO)] if u == 2 else [])
    monkeypatch.setattr(repositorio_notificaciones, "contar_no_leidas", lambda _c, u: 1 if u == 2 else 0)
    monkeypatch.setattr(repositorio_notificaciones, "marcar_leidas", marcar)
    return estado


def test_canje_exitoso(cliente_api, repos):
    r = cliente_api.post("/api/v1/mi/promociones/4/canje", headers=cabecera("cliente"))
    assert r.status_code == 200
    assert r.json() == {
        "id_canje": 9,
        "saldo": 370,
        "cupos_disponibles": 48,
        "estado_promocion": "Activa",
        "codigo": "AC-7KQ2-M9XD",
        "descuento": 20.0,
        "vence": "2026-12-19",
        "aplica_a": "Todos",
        "tope_descuento": None,
    }
    assert repos["llamadas"] == [("canje", 1, 4)]  # el cliente sale de la sesión


@pytest.mark.parametrize(
    ("mensaje", "codigo", "estado_http"),
    [
        ("Te faltan 350 puntos para esta promoción", 50707, 422),
        ("Ya usaste esta promoción", 50705, 409),
        ("Esta promoción no está disponible para tu nivel", 50703, 422),
        ("Esta promoción ya no tiene cupos", 50704, 409),
        ("Esta promoción no está disponible", 50702, 422),
        ("Promoción no encontrada", 50701, 404),
    ],
)
def test_condiciones_del_canje(cliente_api, repos, mensaje, codigo, estado_http):
    repos["error"] = error_sql(mensaje, codigo)
    r = cliente_api.post("/api/v1/mi/promociones/4/canje", headers=cabecera("cliente"))
    assert r.status_code == estado_http and r.json() == {"detail": mensaje, "codigo": codigo}


@pytest.mark.parametrize("perfil", ["servicio", "marketing", "admin"])
def test_solo_el_cliente_canjea(cliente_api, repos, perfil):
    assert cliente_api.post("/api/v1/mi/promociones/4/canje", headers=cabecera(perfil)).status_code == 403


def test_la_lista_marca_la_promocion_ya_canjeada(cliente_api, repos):
    r = cliente_api.get("/api/v1/mi/promociones", headers=cabecera("cliente"))
    assert r.status_code == 200 and r.json()[0]["ya_canjeada"] is True


def test_avisos_del_cliente(cliente_api, repos):
    r = cliente_api.get("/api/v1/mi/notificaciones", headers=cabecera("cliente"))
    assert r.status_code == 200
    assert r.json()["items"][0]["mensaje"] == "Tienes una nueva promoción: Noche de ruleta VIP"
    assert cliente_api.get("/api/v1/mi/notificaciones/no-leidas", headers=cabecera("cliente")).json() == {
        "no_leidas": 1
    }


def test_marcar_todos_como_leidos(cliente_api, repos):
    r = cliente_api.post("/api/v1/mi/notificaciones/leer", json={}, headers=cabecera("cliente"))
    assert r.status_code == 200 and r.json() == {"marcadas": 1}
    assert repos["llamadas"] == [("marcar", 2, None)]


def test_marcar_algunos_usa_el_usuario_de_la_sesion(cliente_api, repos):
    cliente_api.post("/api/v1/mi/notificaciones/leer", json={"ids": [5, 7]}, headers=cabecera("cliente2"))
    assert repos["llamadas"] == [("marcar", 3, [5, 7])]


def test_avisos_sin_sesion(cliente_api, repos):
    assert cliente_api.get("/api/v1/mi/notificaciones").status_code == 401
