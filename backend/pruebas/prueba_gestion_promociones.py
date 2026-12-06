"""Creación, edición, aprobación y devolución de promociones."""

from datetime import date, datetime
from decimal import Decimal

import pytest

from aplicacion.repositorios import promociones as repositorio_promociones
from pruebas.utilidades import cabecera, error_sql

NUEVA = {
    "codigo": " promo010 ",
    "nombre": "Noche de blackjack",
    "descripcion": "Mesa reservada",
    "descuento": 15,
    "puntos_requeridos": 200,
    "cupos": 40,
    "fecha_inicio": "2026-11-20",
    "fecha_fin": "2026-12-20",
    "segmentos": [4, 3, 3],
}
DETALLE = {
    "id_promocion": 10,
    "codigo": "PROMO010",
    "nombre": "Noche de blackjack",
    "descripcion": "Mesa reservada",
    "descuento": Decimal("15.00"),
    "puntos_requeridos": 200,
    "cupos": 40,
    "cupos_disponibles": 40,
    "canjes": 0,
    "fecha_inicio": date(2026, 11, 20),
    "fecha_fin": date(2026, 12, 20),
    "estado": "Borrador",
    "autor": "Diego Ramos",
    "observacion_revision": None,
    "fecha_aprobacion": None,
    "segmentos_json": "[3,4]",
    "segmentos": "Oro, VIP",
}


@pytest.fixture
def repo(monkeypatch):
    estado = {"llamadas": [], "error": None, "detalle": dict(DETALLE)}

    def registrar(nombre):
        def fn(_c, *args, **kw):
            estado["llamadas"].append((nombre, args, kw))
            if estado["error"]:
                raise estado["error"]
            return {"crear": 10, "aprobar": {"id_promocion": 10, "estado": "Activa", "avisos": 3}}.get(nombre)

        return fn

    for nombre in ("crear", "actualizar", "aprobar", "devolver"):
        monkeypatch.setattr(repositorio_promociones, nombre, registrar(nombre))
    monkeypatch.setattr(repositorio_promociones, "obtener", lambda _c, i: estado["detalle"] if i == 10 else None)
    monkeypatch.setattr(
        repositorio_promociones,
        "listar",
        lambda _c, e, p, t: [
            {**{k: v for k, v in DETALLE.items() if k not in ("descripcion", "segmentos_json")}, "total": 1}
        ],
    )
    return estado


def test_marketing_crea_en_borrador_con_autor_y_segmentos(cliente_api, repo):
    r = cliente_api.post("/api/v1/promociones", json=NUEVA, headers=cabecera("marketing"))
    assert r.status_code == 201
    assert r.json()["estado"] == "Borrador" and r.json()["ids_segmentos"] == [3, 4]
    nombre, args, kw = repo["llamadas"][0]
    assert nombre == "crear" and args == (3,)  # id_empleado de EMP003
    assert kw["codigo"] == "PROMO010" and kw["segmentos"] == [3, 4]


def test_codigo_repetido(cliente_api, repo):
    repo["error"] = error_sql("Ya existe una promoción con ese código", 50601)
    r = cliente_api.post("/api/v1/promociones", json=NUEVA, headers=cabecera("marketing"))
    assert r.status_code == 409 and r.json()["detail"] == "Ya existe una promoción con ese código"


def test_fechas_invertidas(cliente_api, repo):
    datos = {**NUEVA, "fecha_inicio": "2026-12-20", "fecha_fin": "2026-11-20"}
    r = cliente_api.post("/api/v1/promociones", json=datos, headers=cabecera("marketing"))
    assert r.status_code == 422
    assert r.json()["detail"] == "La fecha de fin no puede ser anterior a la fecha de inicio"
    assert repo["llamadas"] == []


@pytest.mark.parametrize(
    "cambio", [{"segmentos": []}, {"descuento": 120}, {"cupos": 0}, {"puntos_requeridos": -1}, {"nombre": "  "}]
)
def test_datos_no_validos(cliente_api, repo, cambio):
    r = cliente_api.post("/api/v1/promociones", json={**NUEVA, **cambio}, headers=cabecera("marketing"))
    assert r.status_code == 422 and repo["llamadas"] == []


def test_editar_fuera_de_borrador(cliente_api, repo):
    repo["error"] = error_sql("Solo se pueden editar promociones en Borrador", 50610)
    r = cliente_api.put("/api/v1/promociones/10", json=NUEVA, headers=cabecera("marketing"))
    assert r.status_code == 409 and "Borrador" in r.json()["detail"]


def test_el_administrador_aprueba(cliente_api, repo):
    r = cliente_api.post("/api/v1/promociones/10/aprobar", headers=cabecera("admin"))
    assert r.status_code == 200 and r.json() == {"id_promocion": 10, "estado": "Activa", "avisos": 3}
    assert repo["llamadas"][0] == ("aprobar", (10, 1), {})


def test_marketing_no_puede_aprobar_ni_devolver(cliente_api, repo):
    assert cliente_api.post("/api/v1/promociones/10/aprobar", headers=cabecera("marketing")).status_code == 403
    r = cliente_api.post("/api/v1/promociones/10/devolver", json={"observacion": "x"}, headers=cabecera("marketing"))
    assert r.status_code == 403 and repo["llamadas"] == []


def test_devolver_sin_observacion(cliente_api, repo):
    r = cliente_api.post("/api/v1/promociones/10/devolver", json={"observacion": "   "}, headers=cabecera("admin"))
    assert r.status_code == 422
    assert r.json()["detail"] == "La observación es obligatoria para devolver la promoción"


def test_devolver_con_observacion(cliente_api, repo):
    repo["detalle"] = {**DETALLE, "observacion_revision": "Ajusta el descuento"}
    r = cliente_api.post(
        "/api/v1/promociones/10/devolver", json={"observacion": " Ajusta el descuento "}, headers=cabecera("admin")
    )
    assert r.status_code == 200 and r.json()["observacion_revision"] == "Ajusta el descuento"
    assert repo["llamadas"][0] == ("devolver", (10, 1, "Ajusta el descuento"), {})


def test_lista_filtrada_por_estado(cliente_api, repo):
    r = cliente_api.get("/api/v1/promociones", params={"estado": "Borrador"}, headers=cabecera("admin"))
    assert r.status_code == 200 and r.json()["items"][0]["autor"] == "Diego Ramos"
    assert (
        cliente_api.get("/api/v1/promociones", params={"estado": "Otro"}, headers=cabecera("admin")).status_code == 422
    )


def test_promocion_inexistente(cliente_api, repo):
    assert cliente_api.get("/api/v1/promociones/999", headers=cabecera("marketing")).status_code == 404


@pytest.mark.parametrize("perfil", ["servicio", "operaciones", "cliente"])
def test_otros_perfiles_no_gestionan_promociones(cliente_api, repo, perfil):
    assert cliente_api.get("/api/v1/promociones", headers=cabecera(perfil)).status_code == 403


def test_fecha_de_aprobacion_se_serializa(cliente_api, repo):
    repo["detalle"] = {**DETALLE, "estado": "Activa", "fecha_aprobacion": datetime(2026, 11, 19, 10)}
    assert (
        cliente_api.get("/api/v1/promociones/10", headers=cabecera("admin"))
        .json()["fecha_aprobacion"]
        .startswith("2026-11-19")
    )
