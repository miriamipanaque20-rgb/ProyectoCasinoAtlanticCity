"""Portal del cliente: inicio, historial de puntos y promociones disponibles."""

from datetime import date, datetime

import pytest

from aplicacion.repositorios import clientes as repositorio_clientes
from aplicacion.repositorios import promociones as repositorio_promociones
from aplicacion.repositorios import puntos as repositorio_puntos
from pruebas.utilidades import cabecera

PERFIL = {
    "id_cliente": 1,
    "dni": "74125896",
    "nombres": "Carlos",
    "apellidos": "Ramirez Torres",
    "telefono": "987654321",
    "correo": "cliente1@atlanticcity.pe",
    "fecha_registro": date(2026, 11, 1),
    "id_usuario": 2,
    "estado": "Activo",
    "segmento": "Oro",
    "saldo": 270,
    "id_referente": None,
    "dni_referente": None,
    "nombre_referente": None,
}
MOVS = [
    {
        "id_movimiento": 3,
        "fecha": datetime(2026, 11, 19, 10),
        "concepto": "Cliente referido",
        "tipo_movimiento": "Acumulacion",
        "puntos": 200,
        "saldo": 270,
        "total": 3,
    },
    {
        "id_movimiento": 2,
        "fecha": datetime(2026, 11, 5, 19),
        "concepto": "Canje de puntos",
        "tipo_movimiento": "Canje",
        "puntos": -30,
        "saldo": 70,
        "total": 3,
    },
]
PROMO = {
    "id_promocion": 1,
    "codigo": "PROMO001",
    "nombre": "Descuento especial VIP",
    "descripcion": "Para Oro y VIP",
    "descuento": 15.0,
    "puntos_requeridos": 500,
    "fecha_inicio": date(2026, 11, 1),
    "fecha_fin": date(2026, 12, 31),
    "cupos_disponibles": 99,
    "puntos_faltantes": 230,
}


@pytest.fixture
def repos(monkeypatch):
    llamadas = []

    def listar_movimientos(_c, id_cliente, **kw):
        llamadas.append((id_cliente, kw))
        return MOVS

    monkeypatch.setattr(repositorio_clientes, "obtener_perfil", lambda _c, i: PERFIL if i == 1 else None)
    monkeypatch.setattr(repositorio_puntos, "listar_movimientos", listar_movimientos)
    monkeypatch.setattr(repositorio_promociones, "listar_disponibles", lambda _c, i: [PROMO] if i == 1 else [])
    return llamadas


def test_inicio_del_cliente(cliente_api, repos):
    r = cliente_api.get("/api/v1/mi/inicio", headers=cabecera("cliente"))
    assert r.status_code == 200
    cuerpo = r.json()
    assert cuerpo["perfil"]["saldo"] == 270 and cuerpo["perfil"]["segmento"] == "Oro"
    assert cuerpo["perfil"]["fecha_registro"] == "2026-11-01"
    assert cuerpo["perfil"]["dni"] == "74125896"  # el cliente ve sus datos completos
    assert [m["id_movimiento"] for m in cuerpo["ultimos_movimientos"]] == [3, 2]
    assert repos[0] == (1, {"pagina": 1, "tamano": 5})
    assert cuerpo["promociones"][0]["codigo"] == "PROMO001"


def test_el_cliente_sale_del_token_y_no_de_la_peticion(cliente_api, repos):
    cliente_api.get("/api/v1/mi/puntos/movimientos", params={"id_cliente": 2}, headers=cabecera("cliente"))
    assert repos[0][0] == 1


def test_historial_con_filtros(cliente_api, repos):
    r = cliente_api.get(
        "/api/v1/mi/puntos/movimientos",
        params={
            "desde": "2026-11-01",
            "hasta": "2026-11-30",
            "tipo": "Canje",
            "concepto": "canje",
            "pagina": 2,
            "tamano": 10,
        },
        headers=cabecera("cliente"),
    )
    assert r.status_code == 200
    assert repos[0][1] == {
        "desde": date(2026, 11, 1),
        "hasta": date(2026, 11, 30),
        "tipo": "Canje",
        "concepto": "canje",
        "pagina": 2,
        "tamano": 10,
    }
    cuerpo = r.json()
    assert cuerpo["total"] == 3 and cuerpo["pagina"] == 2
    assert cuerpo["items"][1]["saldo"] == 70  # saldo acumulado de la fila


def test_tipo_de_movimiento_no_valido(cliente_api, repos):
    r = cliente_api.get("/api/v1/mi/puntos/movimientos", params={"tipo": "Bono"}, headers=cabecera("cliente"))
    assert r.status_code == 422 and repos == []


def test_rango_de_fechas_invertido(cliente_api, repos):
    r = cliente_api.get(
        "/api/v1/mi/puntos/movimientos",
        params={"desde": "2026-11-30", "hasta": "2026-11-01"},
        headers=cabecera("cliente"),
    )
    assert r.status_code == 422 and "fecha inicial" in r.json()["detail"]


def test_promociones_con_puntos_faltantes(cliente_api, repos):
    r = cliente_api.get("/api/v1/mi/promociones", headers=cabecera("cliente"))
    assert r.status_code == 200
    assert r.json()[0]["puntos_faltantes"] == 230 and r.json()[0]["cupos_disponibles"] == 99


def test_sin_promociones(cliente_api, repos):
    assert cliente_api.get("/api/v1/mi/promociones", headers=cabecera("cliente2")).json() == []


@pytest.mark.parametrize("perfil", ["servicio", "admin"])
def test_el_portal_del_cliente_es_solo_para_clientes(cliente_api, repos, perfil):
    assert cliente_api.get("/api/v1/mi/inicio", headers=cabecera(perfil)).status_code == 403


def test_portal_sin_sesion(cliente_api, repos):
    assert cliente_api.get("/api/v1/mi/inicio").status_code == 401
