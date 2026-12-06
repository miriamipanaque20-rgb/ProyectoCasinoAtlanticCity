"""Anulación de comprobantes, ajustes de puntos, suspensión y reactivación de promociones,
y promociones con alcance, tope de descuento y juego. Usa repositorios simulados."""

from datetime import date, datetime

import pytest

from aplicacion.repositorios import comprobantes as repositorio_comprobantes
from aplicacion.repositorios import promociones as repositorio_promociones
from aplicacion.repositorios import puntos as repositorio_puntos
from pruebas.utilidades import cabecera, error_sql

URL_ANULAR = "/api/v1/clientes/1/comprobantes/7/anular"
URL_AJUSTE = "/api/v1/clientes/1/puntos/ajustes"

DETALLE = {
    "id_promocion": 9,
    "codigo": "RESTO20",
    "nombre": "Cena 20 %",
    "descripcion": "Descuento en el restaurante",
    "descuento": 20,
    "puntos_requeridos": 0,
    "cupos": 10,
    "cupos_disponibles": 10,
    "canjes": 0,
    "fecha_inicio": date(2026, 11, 1),
    "fecha_fin": date(2026, 12, 31),
    "estado": "Borrador",
    "autor": "Diego Ramos",
    "segmentos": "Oro",
    "observacion_revision": None,
    "fecha_aprobacion": None,
    "segmentos_json": "[3]",
    "aplica_a": "Restaurante",
    "tope_descuento": 50,
    "id_juego": 1,
    "juego": "Ruleta",
    "motivo_suspension": None,
    "fecha_suspension": None,
}
PROMO_IN = {
    "codigo": "RESTO20",
    "nombre": "Cena 20 %",
    "descripcion": "Descuento en el restaurante",
    "descuento": 20,
    "puntos_requeridos": 0,
    "cupos": 10,
    "fecha_inicio": "2026-11-01",
    "fecha_fin": "2026-12-31",
    "segmentos": [3],
    "aplica_a": "Restaurante",
    "tope_descuento": 50,
    "id_juego": 1,
}


# ---------------------------------------------------------------- anulación de comprobantes


@pytest.fixture
def anulaciones(monkeypatch):
    llamadas: list = []

    def anular(_c, id_cliente, id_comprobante, motivo, id_usuario):
        llamadas.append((id_cliente, id_comprobante, motivo, id_usuario))
        return {"id_comprobante": id_comprobante, "numero": "B001-000123", "puntos_descontados": 25, "saldo": 645}

    monkeypatch.setattr(repositorio_comprobantes, "anular", anular)
    return llamadas


@pytest.mark.parametrize("perfil", ["servicio", "admin"])
def test_anular_comprobante(cliente_api, anulaciones, perfil):
    r = cliente_api.post(URL_ANULAR, json={"motivo": "  Monto mal digitado "}, headers=cabecera(perfil))
    assert r.status_code == 200
    assert r.json() == {"id_comprobante": 7, "numero": "B001-000123", "puntos_descontados": 25, "saldo": 645}
    assert anulaciones[0][:3] == (1, 7, "Monto mal digitado")
    registro = cliente_api.auditoria[-1]
    assert registro["accion"] == "Anulación de comprobante"
    assert "B001-000123" in registro["detalle"] and "-25 puntos" in registro["detalle"]
    assert "Monto mal digitado" in registro["detalle"]


def test_anular_sin_motivo(cliente_api, anulaciones):
    r = cliente_api.post(URL_ANULAR, json={"motivo": "   "}, headers=cabecera("servicio"))
    assert r.status_code == 422
    assert anulaciones == []


@pytest.mark.parametrize("perfil", ["marketing", "cliente", "desarrollo"])
def test_anular_otras_gerencias(cliente_api, anulaciones, perfil):
    r = cliente_api.post(URL_ANULAR, json={"motivo": "X"}, headers=cabecera(perfil))
    assert r.status_code == 403
    assert anulaciones == []


@pytest.mark.parametrize(
    ("mensaje", "codigo", "estado_http"),
    [
        ("Comprobante no encontrado", 50906, 404),
        ("El comprobante ya está anulado", 50907, 409),
        ("El saldo del cliente (20 puntos) no alcanza para descontar los 50 puntos de este comprobante", 50909, 422),
    ],
)
def test_anular_errores_de_la_base(cliente_api, monkeypatch, mensaje, codigo, estado_http):
    def falla(*_a, **_k):
        raise error_sql(mensaje, codigo)

    monkeypatch.setattr(repositorio_comprobantes, "anular", falla)
    r = cliente_api.post(URL_ANULAR, json={"motivo": "Error"}, headers=cabecera("servicio"))
    assert r.status_code == estado_http
    assert r.json()["detail"] == mensaje
    assert cliente_api.auditoria == []


def test_lista_de_comprobantes_con_estado(cliente_api, monkeypatch):
    fila = {
        "id_comprobante": 7,
        "tipo": "Boleta",
        "numero": "B001-000123",
        "fecha_emision": date(2026, 11, 10),
        "total": 255.9,
        "puntos": 25,
        "estado": "Anulado",
        "motivo_anulacion": "Monto mal digitado",
        "fecha_anulacion": datetime(2026, 11, 19, 10, 0),
    }
    monkeypatch.setattr(repositorio_comprobantes, "listar_por_cliente", lambda _c, _i: [fila])
    r = cliente_api.get("/api/v1/clientes/1/comprobantes", headers=cabecera("servicio"))
    assert r.status_code == 200
    assert r.json()[0]["estado"] == "Anulado" and r.json()[0]["motivo_anulacion"] == "Monto mal digitado"


# ---------------------------------------------------------------- ajuste de puntos


@pytest.fixture
def ajustes(monkeypatch):
    llamadas: list = []

    def ajustar(_c, id_cliente, puntos, motivo):
        llamadas.append((id_cliente, puntos, motivo))
        return 710

    monkeypatch.setattr(repositorio_puntos, "ajustar", ajustar)
    return llamadas


def test_ajuste_del_administrador(cliente_api, ajustes):
    r = cliente_api.post(URL_AJUSTE, json={"puntos": 40, "motivo": "Visita no registrada"}, headers=cabecera("admin"))
    assert r.status_code == 200 and r.json() == {"saldo": 710}
    assert ajustes == [(1, 40, "Visita no registrada")]
    assert cliente_api.auditoria[-1]["accion"] == "Ajuste de puntos"
    assert cliente_api.auditoria[-1]["detalle"].startswith("+40 puntos")


@pytest.mark.parametrize("perfil", ["servicio", "marketing", "cliente"])
def test_ajuste_solo_administrador(cliente_api, ajustes, perfil):
    r = cliente_api.post(URL_AJUSTE, json={"puntos": 40, "motivo": "X"}, headers=cabecera(perfil))
    assert r.status_code == 403
    assert ajustes == []


@pytest.mark.parametrize(
    "cuerpo",
    [{"puntos": 0, "motivo": "X"}, {"puntos": 10001, "motivo": "X"}, {"puntos": -10001, "motivo": "X"},
     {"puntos": 5, "motivo": " "}],
)  # fmt: skip
def test_ajuste_invalido(cliente_api, ajustes, cuerpo):
    r = cliente_api.post(URL_AJUSTE, json=cuerpo, headers=cabecera("admin"))
    assert r.status_code == 422
    assert ajustes == []


def test_ajuste_que_deja_saldo_negativo(cliente_api, monkeypatch):
    mensaje = "El saldo del cliente (30 puntos) no alcanza para restar 100 puntos"

    def falla(*_a, **_k):
        raise error_sql(mensaje, 50909)

    monkeypatch.setattr(repositorio_puntos, "ajustar", falla)
    r = cliente_api.post(URL_AJUSTE, json={"puntos": -100, "motivo": "Error"}, headers=cabecera("admin"))
    assert r.status_code == 422 and r.json()["detail"] == mensaje


def test_historial_filtra_ajustes(cliente_api, monkeypatch):
    recibido = {}

    def listar(_c, _i, **filtros):
        recibido.update(filtros)
        return []

    monkeypatch.setattr(repositorio_puntos, "listar_movimientos", listar)
    r = cliente_api.get("/api/v1/mi/puntos/movimientos?tipo=Ajuste", headers=cabecera("cliente"))
    assert r.status_code == 200
    assert recibido["tipo"] == "Ajuste"


# ---------------------------------------------------------------- alcance, tope y juego


@pytest.fixture
def promos(monkeypatch):
    estado = {"creada": None}

    def crear(_c, id_empleado, **datos):
        estado["creada"] = datos
        return 9

    monkeypatch.setattr(repositorio_promociones, "crear", crear)
    monkeypatch.setattr(repositorio_promociones, "obtener", lambda _c, _i: dict(DETALLE))
    return estado


def test_crear_con_alcance_tope_y_juego(cliente_api, promos):
    r = cliente_api.post("/api/v1/promociones", json=PROMO_IN, headers=cabecera("marketing"))
    assert r.status_code == 201
    assert promos["creada"]["aplica_a"] == "Restaurante"
    assert promos["creada"]["tope_descuento"] == 50 and promos["creada"]["id_juego"] == 1
    datos = r.json()
    assert datos["aplica_a"] == "Restaurante" and datos["juego"] == "Ruleta" and float(datos["tope_descuento"]) == 50


def test_alcance_por_defecto(cliente_api, promos):
    cuerpo = {k: v for k, v in PROMO_IN.items() if k not in ("aplica_a", "tope_descuento", "id_juego")}
    r = cliente_api.post("/api/v1/promociones", json=cuerpo, headers=cabecera("marketing"))
    assert r.status_code == 201
    assert promos["creada"]["aplica_a"] == "Todos"
    assert promos["creada"]["tope_descuento"] is None and promos["creada"]["id_juego"] is None


@pytest.mark.parametrize("cambio", [{"aplica_a": "Spa"}, {"tope_descuento": 0}, {"tope_descuento": 100001}])
def test_alcance_o_tope_invalidos(cliente_api, promos, cambio):
    r = cliente_api.post("/api/v1/promociones", json={**PROMO_IN, **cambio}, headers=cabecera("marketing"))
    assert r.status_code == 422
    assert promos["creada"] is None


def test_juego_inexistente(cliente_api, monkeypatch):
    def falla(*_a, **_k):
        raise error_sql("El juego elegido no existe", 50617)

    monkeypatch.setattr(repositorio_promociones, "crear", falla)
    r = cliente_api.post("/api/v1/promociones", json={**PROMO_IN, "id_juego": 999}, headers=cabecera("marketing"))
    assert r.status_code == 422 and r.json()["detail"] == "El juego elegido no existe"


def test_tarjeta_del_cliente_con_alcance_y_juego(cliente_api, monkeypatch):
    promo = {
        "id_promocion": 9,
        "codigo": "RESTO20",
        "nombre": "Cena 20 %",
        "descripcion": "Descuento en el restaurante",
        "descuento": 20,
        "puntos_requeridos": 0,
        "fecha_inicio": date(2026, 11, 1),
        "fecha_fin": date(2026, 12, 31),
        "cupos_disponibles": 10,
        "puntos_faltantes": 0,
        "ya_canjeada": False,
        "aplica_a": "Restaurante",
        "tope_descuento": 50,
        "juego": "Ruleta",
    }
    monkeypatch.setattr(repositorio_promociones, "listar_disponibles", lambda _c, _i: [promo])
    r = cliente_api.get("/api/v1/mi/promociones", headers=cabecera("cliente"))
    assert r.status_code == 200
    assert r.json()[0]["aplica_a"] == "Restaurante" and r.json()[0]["tope_descuento"] == 50
    assert r.json()[0]["juego"] == "Ruleta"


# ---------------------------------------------------------------- suspensión y reactivación


@pytest.fixture
def ciclo(monkeypatch):
    llamadas: list = []

    def suspender(_c, id_promocion, id_usuario, motivo):
        llamadas.append(("suspender", id_promocion, id_usuario, motivo))
        return {"id_promocion": id_promocion, "estado": "Suspendida", "avisos": 30}

    def reactivar(_c, id_promocion, id_usuario):
        llamadas.append(("reactivar", id_promocion, id_usuario))
        return {"id_promocion": id_promocion, "estado": "Activa", "avisos": 12}

    monkeypatch.setattr(repositorio_promociones, "suspender", suspender)
    monkeypatch.setattr(repositorio_promociones, "reactivar", reactivar)
    return llamadas


@pytest.mark.parametrize(("perfil", "id_usuario"), [("marketing", 6), ("admin", 1)])
def test_suspender(cliente_api, ciclo, perfil, id_usuario):
    r = cliente_api.post("/api/v1/promociones/9/suspender", json={"motivo": "Descuento mal configurado"},
                    headers=cabecera(perfil))  # fmt: skip
    assert r.status_code == 200
    assert r.json() == {"id_promocion": 9, "estado": "Suspendida", "avisos": 30}
    assert ciclo == [("suspender", 9, id_usuario, "Descuento mal configurado")]
    assert cliente_api.auditoria[-1]["accion"] == "Suspensión de promoción"
    assert cliente_api.auditoria[-1]["detalle"] == "Descuento mal configurado"


def test_suspender_sin_motivo(cliente_api, ciclo):
    r = cliente_api.post("/api/v1/promociones/9/suspender", json={"motivo": ""}, headers=cabecera("marketing"))
    assert r.status_code == 422 and ciclo == []


@pytest.mark.parametrize("perfil", ["servicio", "cliente"])
def test_suspender_sin_permiso(cliente_api, ciclo, perfil):
    r = cliente_api.post("/api/v1/promociones/9/suspender", json={"motivo": "X"}, headers=cabecera(perfil))
    assert r.status_code == 403 and ciclo == []


def test_suspender_en_borrador(cliente_api, monkeypatch):
    def falla(*_a, **_k):
        raise error_sql("Solo se suspenden promociones Aprobadas o Activas", 50618)

    monkeypatch.setattr(repositorio_promociones, "suspender", falla)
    r = cliente_api.post("/api/v1/promociones/9/suspender", json={"motivo": "X"}, headers=cabecera("marketing"))
    assert r.status_code == 409


def test_reactivar_solo_administrador(cliente_api, ciclo):
    r = cliente_api.post("/api/v1/promociones/9/reactivar", headers=cabecera("marketing"))
    assert r.status_code == 403 and ciclo == []
    r = cliente_api.post("/api/v1/promociones/9/reactivar", headers=cabecera("admin"))
    assert r.status_code == 200 and r.json()["estado"] == "Activa"
    assert ciclo == [("reactivar", 9, 1)]
    assert cliente_api.auditoria[-1]["accion"] == "Reactivación de promoción"


@pytest.mark.parametrize(
    ("mensaje", "codigo", "estado_http"),
    [("Solo se reactivan promociones Suspendidas", 50620, 409),
     ("La promoción ya venció y no se puede reactivar", 50621, 422)],
)  # fmt: skip
def test_reactivar_errores(cliente_api, monkeypatch, mensaje, codigo, estado_http):
    def falla(*_a, **_k):
        raise error_sql(mensaje, codigo)

    monkeypatch.setattr(repositorio_promociones, "reactivar", falla)
    r = cliente_api.post("/api/v1/promociones/9/reactivar", headers=cabecera("admin"))
    assert r.status_code == estado_http and r.json()["detail"] == mensaje


def test_filtro_suspendida(cliente_api, monkeypatch):
    recibido = {}

    def listar(_c, estado, pagina, tamano):
        recibido["estado"] = estado
        return [{**DETALLE, "estado": "Suspendida", "motivo_suspension": "Error", "total": 1}]

    monkeypatch.setattr(repositorio_promociones, "listar", listar)
    r = cliente_api.get("/api/v1/promociones?estado=Suspendida", headers=cabecera("marketing"))
    assert r.status_code == 200 and recibido["estado"] == "Suspendida"
    assert r.json()["items"][0]["motivo_suspension"] == "Error"


def test_canje_de_otro_juego(cliente_api, monkeypatch):
    from aplicacion.repositorios import canjes as repositorio_canjes

    def falla(*_a, **_k):
        raise error_sql("Esta promoción es para clientes que juegan Ruleta", 50713)

    monkeypatch.setattr(repositorio_canjes, "registrar", falla)
    r = cliente_api.post("/api/v1/mi/promociones/9/canje", headers=cabecera("cliente"))
    assert r.status_code == 422 and r.json()["detail"] == "Esta promoción es para clientes que juegan Ruleta"
