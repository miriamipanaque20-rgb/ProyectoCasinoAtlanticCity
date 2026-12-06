"""Reporte de desempeño de promociones. Usa repositorios simulados."""

from datetime import date, timedelta
from decimal import Decimal

import pytest

from aplicacion.repositorios import reportes as repositorio_reportes
from pruebas.utilidades import cabecera

HOY = date.today()
FILA = {
    "id_promocion": 1,
    "codigo": "PROMO001",
    "nombre": "Descuento especial VIP",
    "estado": "Activa",
    "fecha_inicio": date(2026, 11, 1),
    "fecha_fin": date(2026, 12, 31),
    "puntos_requeridos": 500,
    "cupos": 100,
    "segmentos": "Oro, VIP",
    "canjes_periodo": 3,
    "puntos_canjeados": 1500,
    "cupos_usados": 4,
    "porcentaje_uso": Decimal("4.0"),
    "total": 1,
}


@pytest.fixture
def repo(monkeypatch):
    llamadas = []

    def consultar(_c, desde, hasta, estado, id_segmento, pagina, tamano):
        llamadas.append((desde, hasta, estado, id_segmento, pagina, tamano))
        return [dict(FILA)]

    monkeypatch.setattr(repositorio_reportes, "promociones", consultar)
    return llamadas


@pytest.mark.parametrize(
    ("perfil", "esperado"),
    [
        ("desarrollo", 200),
        ("marketing", 200),
        ("admin", 200),
        ("operaciones", 403),
        ("servicio", 403),
        ("cliente", 403),
    ],
)
def test_permisos_del_reporte_de_promociones(cliente_api, repo, perfil, esperado):
    assert cliente_api.get("/api/v1/reportes/promociones", headers=cabecera(perfil)).status_code == esperado


def test_reporte_de_promociones_por_defecto_ultimos_90_dias(cliente_api, repo):
    r = cliente_api.get("/api/v1/reportes/promociones", headers=cabecera("desarrollo"))
    item = r.json()["items"][0]
    assert item["canjes_periodo"] == 3 and item["puntos_canjeados"] == 1500
    assert item["cupos_usados"] == 4 and item["porcentaje_uso"] == "4.0" and item["segmentos"] == "Oro, VIP"
    assert repo[0][:2] == (HOY - timedelta(days=90), HOY)


def test_filtros_del_reporte_de_promociones(cliente_api, repo):
    r = cliente_api.get(
        "/api/v1/reportes/promociones?desde=2026-10-01&hasta=2026-11-19&estado=Activa&id_segmento=3&pagina=2",
        headers=cabecera("marketing"),
    )
    assert r.status_code == 200
    assert repo[0] == (date(2026, 10, 1), date(2026, 11, 19), "Activa", 3, 2, 20)


def test_estado_invalido_no_consulta(cliente_api, repo):
    r = cliente_api.get("/api/v1/reportes/promociones?estado=Cancelada", headers=cabecera("marketing"))
    assert r.status_code == 422 and repo == []


@pytest.mark.parametrize(
    ("desde", "hasta", "mensaje"),
    [
        ("2026-06-10", "2026-06-01", "La fecha inicial no puede ser posterior a la final"),
        ("2025-01-01", "2026-01-02", "El periodo no puede superar 366 días"),
    ],
)
def test_periodo_invalido_no_consulta(cliente_api, repo, desde, hasta, mensaje):
    r = cliente_api.get(f"/api/v1/reportes/promociones?desde={desde}&hasta={hasta}", headers=cabecera("admin"))
    assert r.status_code == 422 and r.json()["detail"] == mensaje and repo == []
