"""Segmentación de clientes y permisos del panel de Marketing."""

from datetime import date, datetime
from decimal import Decimal

import pytest

from aplicacion.repositorios import segmentacion as repositorio_segmentacion
from aplicacion.servicios.autenticacion import vista_para
from pruebas.utilidades import cabecera

FILA = {
    "id_cliente": 1,
    "nombres": "Carlos",
    "apellidos": "Ramirez Torres",
    "id_segmento": 3,
    "segmento": "Oro",
    "segmento_desde": date(2026, 11, 1),
    "visitas_90": 12,
    "gasto_90": Decimal("150.00"),
    "id_juego_afinidad": 1,
    "afinidad": "Ruleta",
    "total": 1,
}
RESUMEN = [{"id_segmento": 4, "segmento": "VIP", "clientes": 0}, {"id_segmento": 3, "segmento": "Oro", "clientes": 1}]
ULTIMA = {
    "automatica_hoy": True,
    "id_ejecucion": 7,
    "fecha": datetime(2026, 11, 19, 6),
    "origen": "Automatico",
    "clientes_evaluados": 2,
    "cambios": 0,
}


@pytest.fixture
def repo(monkeypatch):
    llamadas = []

    def listar(_c, id_segmento, id_juego, pagina, tamano):
        llamadas.append(("listar", id_segmento, id_juego, pagina, tamano))
        return [dict(FILA)]

    def recalcular(_c, origen, id_usuario):
        llamadas.append(("recalcular", origen, id_usuario))
        return {"id_ejecucion": 8, "clientes_evaluados": 2, "cambios": 1}

    monkeypatch.setattr(repositorio_segmentacion, "listar_clientes", listar)
    monkeypatch.setattr(repositorio_segmentacion, "recalcular", recalcular)
    monkeypatch.setattr(repositorio_segmentacion, "resumen", lambda _c: RESUMEN)
    monkeypatch.setattr(repositorio_segmentacion, "ultima_ejecucion", lambda _c: dict(ULTIMA))
    monkeypatch.setattr(
        repositorio_segmentacion,
        "resumen_marketing",
        lambda _c: {"clientes": 2, "por_aprobar": 1, "activas": 3, "canjes_mes": 2},
    )
    return llamadas


def test_marketing_ve_clientes_por_segmento_sin_gasto_ni_datos_sensibles(cliente_api, repo):
    r = cliente_api.get(
        "/api/v1/marketing/segmentos/clientes", params={"id_segmento": 3, "id_juego": 1}, headers=cabecera("marketing")
    )
    assert r.status_code == 200
    fila = r.json()["items"][0]
    assert fila["afinidad"] == "Ruleta" and fila["visitas_90"] == 12
    assert "gasto_90" not in fila and "dni" not in fila and "telefono" not in fila
    assert repo[0] == ("listar", 3, 1, 1, 20)


def test_el_administrador_ve_el_gasto(cliente_api, repo):
    r = cliente_api.get("/api/v1/marketing/segmentos/clientes", headers=cabecera("admin"))
    assert r.status_code == 200 and r.json()["items"][0]["gasto_90"] == "150.00"


def test_distribucion_por_segmento_y_ultima_ejecucion(cliente_api, repo):
    r = cliente_api.get("/api/v1/marketing/segmentos", headers=cabecera("marketing"))
    assert r.status_code == 200
    cuerpo = r.json()
    assert [s["segmento"] for s in cuerpo["segmentos"]] == ["VIP", "Oro"]
    assert cuerpo["ultima_ejecucion"]["origen"] == "Automatico" and "automatica_hoy" not in cuerpo["ultima_ejecucion"]


def test_recalcular_ahora_queda_como_manual_con_el_usuario(cliente_api, repo):
    r = cliente_api.post("/api/v1/marketing/segmentos/recalcular", headers=cabecera("marketing"))
    assert r.status_code == 200 and r.json()["cambios"] == 1
    assert repo[-1] == ("recalcular", "Manual", 6)


def test_resumen_de_marketing(cliente_api, repo):
    r = cliente_api.get("/api/v1/marketing/resumen", headers=cabecera("marketing"))
    assert r.status_code == 200
    cuerpo = r.json()
    assert (cuerpo["por_aprobar"], cuerpo["activas"], cuerpo["canjes_mes"]) == (1, 3, 2)
    assert len(cuerpo["segmentos"]) == 2


@pytest.mark.parametrize("perfil", ["operaciones", "servicio", "cliente"])
def test_otros_perfiles_no_ven_segmentos(cliente_api, repo, perfil):
    assert cliente_api.get("/api/v1/marketing/segmentos", headers=cabecera(perfil)).status_code == 403
    assert cliente_api.post("/api/v1/marketing/segmentos/recalcular", headers=cabecera(perfil)).status_code == 403


def test_marketing_no_ve_perfiles_de_clientes(cliente_api, repo):
    assert cliente_api.get("/api/v1/clientes", headers=cabecera("marketing")).status_code == 403


def test_vista_de_cada_gerencia():
    assert vista_para("Empleado", "Marketing") == "marketing"
    assert vista_para("Empleado", "Servicio al Cliente") == "servicio-cliente"
    assert vista_para("Empleado", "Operaciones") == "automatizacion"
    assert vista_para("Empleado", "TI") == "automatizacion"
    assert vista_para("Empleado", "Desarrollo de Negocios") == "desarrollo-negocios"
    assert vista_para("Empleado", "RRHH") == "gerencia"
    assert vista_para("Administrador", None) == "servicio-cliente"
