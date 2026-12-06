"""Comentarios y reapertura de casos, avisos de casos, importación de comprobantes,
comprobantes enviados por la caja y reportes en CSV. Usa repositorios simulados."""

from datetime import date, datetime
from decimal import Decimal

import pytest

from aplicacion.nucleo.configuracion import obtener_configuracion
from aplicacion.repositorios import casos as repositorio_casos
from aplicacion.repositorios import comprobantes as repositorio_comprobantes
from aplicacion.repositorios import notificaciones as repositorio_notificaciones
from aplicacion.repositorios import reportes as repositorio_reportes
from pruebas.prueba_casos import DETALLE
from pruebas.utilidades import cabecera, error_sql

CLAVE = "clave-de-prueba-de-la-caja"


@pytest.fixture
def casos(monkeypatch):
    llamadas: list = []
    monkeypatch.setattr(repositorio_casos, "comentar", lambda _c, i, t, **kw: llamadas.append(("comentar", i, t, kw)))
    monkeypatch.setattr(repositorio_casos, "reabrir", lambda _c, i, cl, m: llamadas.append(("reabrir", i, cl, m)))
    monkeypatch.setattr(
        repositorio_casos,
        "obtener_detalle",
        lambda _c, i, id_cliente=None: dict(DETALLE) if id_cliente in (None, 1) else None,
    )
    historial = [
        {
            "id_historial": 1,
            "estado_anterior": "Pendiente",
            "estado_nuevo": "Pendiente",
            "comentario": "Adjunto el ticket",
            "fecha_cambio": datetime(2026, 11, 19, 11),
            "empleado": None,
            "tipo": "Comentario",
            "es_cliente": True,
            "cliente": "Carlos Ramirez Torres",
        }
    ]
    monkeypatch.setattr(repositorio_casos, "obtener_historial", lambda _c, i: historial)
    monkeypatch.setattr(repositorio_casos, "listar_adjuntos", lambda _c, i: [])
    return llamadas


# ---------------------------------------------------------------- comentarios y reapertura


def test_cliente_comenta_su_caso(cliente_api, casos):
    r = cliente_api.post(
        "/api/v1/mi/casos/44/comentarios", json={"comentario": " Adjunto el ticket "}, headers=cabecera("cliente")
    )
    assert r.status_code == 200
    assert casos == [("comentar", 44, "Adjunto el ticket", {"id_cliente": 1})]
    paso = r.json()["historial"][0]
    assert paso["tipo"] == "Comentario" and paso["es_cliente"] is True and paso["cliente"] == "Carlos Ramirez Torres"


def test_comentario_vacio(cliente_api, casos):
    r = cliente_api.post("/api/v1/mi/casos/44/comentarios", json={"comentario": "  "}, headers=cabecera("cliente"))
    assert r.status_code == 422 and casos == []


@pytest.mark.parametrize(("perfil", "id_empleado"), [("servicio", 2), ("admin", None)])
def test_servicio_al_cliente_comenta(cliente_api, casos, perfil, id_empleado):
    r = cliente_api.post(
        "/api/v1/casos/44/comentarios", json={"comentario": "Revisamos tus visitas"}, headers=cabecera(perfil)
    )
    assert r.status_code == 200
    assert casos == [("comentar", 44, "Revisamos tus visitas", {"id_empleado": id_empleado})]


def test_marketing_no_comenta_casos(cliente_api, casos):
    r = cliente_api.post("/api/v1/casos/44/comentarios", json={"comentario": "X"}, headers=cabecera("marketing"))
    assert r.status_code == 403 and casos == []


@pytest.mark.parametrize(
    ("mensaje", "codigo", "estado_http"),
    [("Caso no encontrado", 50308, 404), ("El caso está resuelto y no admite comentarios", 50317, 409)],
)
def test_errores_al_comentar(cliente_api, monkeypatch, casos, mensaje, codigo, estado_http):
    def falla(*_a, **_k):
        raise error_sql(mensaje, codigo)

    monkeypatch.setattr(repositorio_casos, "comentar", falla)
    r = cliente_api.post("/api/v1/mi/casos/44/comentarios", json={"comentario": "Hola"}, headers=cabecera("cliente"))
    assert r.status_code == estado_http and r.json()["detail"] == mensaje


def test_cliente_reabre_su_caso(cliente_api, casos):
    r = cliente_api.post(
        "/api/v1/mi/casos/44/reabrir", json={"motivo": "Volvió a ocurrir"}, headers=cabecera("cliente")
    )
    assert r.status_code == 200
    assert casos == [("reabrir", 44, 1, "Volvió a ocurrir")]


@pytest.mark.parametrize(
    ("mensaje", "codigo", "estado_http"),
    [("El plazo de 15 días para reabrir este caso ya venció. Registra un caso nuevo", 50318, 422),
     ("Solo se reabren casos resueltos", 50319, 409)],
)  # fmt: skip
def test_errores_al_reabrir(cliente_api, monkeypatch, casos, mensaje, codigo, estado_http):
    def falla(*_a, **_k):
        raise error_sql(mensaje, codigo)

    monkeypatch.setattr(repositorio_casos, "reabrir", falla)
    r = cliente_api.post("/api/v1/mi/casos/44/reabrir", json={"motivo": "X"}, headers=cabecera("cliente"))
    assert r.status_code == estado_http and r.json()["detail"] == mensaje


def test_reabrir_sin_motivo_y_solo_clientes(cliente_api, casos):
    assert (
        cliente_api.post("/api/v1/mi/casos/44/reabrir", json={"motivo": ""}, headers=cabecera("cliente")).status_code
        == 422
    )
    assert (
        cliente_api.post("/api/v1/mi/casos/44/reabrir", json={"motivo": "X"}, headers=cabecera("servicio")).status_code
        == 403
    )
    assert casos == []


def test_aviso_con_vinculo_al_caso(cliente_api, monkeypatch):
    aviso = {"id_notificacion": 5, "mensaje": "Tu caso AC-1044 se resolvió. Revisa la respuesta",
             "fecha": datetime(2026, 11, 19, 12), "estado": "No leida", "id_promocion": None, "id_incidencia": 44,
             "total": 1}  # fmt: skip
    monkeypatch.setattr(repositorio_notificaciones, "listar", lambda _c, u, p, t: [aviso])
    r = cliente_api.get("/api/v1/mi/notificaciones", headers=cabecera("cliente"))
    assert r.status_code == 200 and r.json()["items"][0]["id_incidencia"] == 44


# ---------------------------------------------------------------- importación de comprobantes


@pytest.fixture
def registros(monkeypatch):
    llamadas: list = []

    def registrar_por_dni(_c, datos):
        if datos.dni == "00000000":
            raise error_sql("No hay un cliente con ese DNI", 50106)
        llamadas.append(datos)
        return {"id_comprobante": 100 + len(llamadas), "puntos": int(datos.total // 10), "saldo": 500}

    monkeypatch.setattr(repositorio_comprobantes, "registrar_por_dni", registrar_por_dni)
    return llamadas


def _subir(cliente_api, contenido: str, nombre="comprobantes.csv", perfil="operaciones"):
    return cliente_api.post(
        "/api/v1/automatizacion/importaciones/comprobantes",
        files={"archivo": (nombre, contenido.encode("utf-8"), "text/csv")},
        headers=cabecera(perfil),
    )


def test_importa_comprobantes_y_resume_cada_fila(cliente_api, registros):
    csv = (
        "dni;tipo;numero;fecha_emision;total\n"
        "74125896;Boleta;b010-000045;2026-11-18;120.50\n"
        "72845963;Factura;F010-9;18/11/2026;300\n"
        "00000000;Boleta;B010-000046;2026-11-18;50\n"
        "74125896;Ticket;B010-000047;2026-11-18;50\n"
        "74125896;Boleta;B010-000048;31/02/2026;50\n"
    )
    r = _subir(cliente_api, csv)
    assert r.status_code == 200
    datos = r.json()
    assert (
        datos["filas_leidas"] == 5 and datos["registrados"] == 2 and datos["puntos"] == 42 and datos["rechazados"] == 3
    )
    assert registros[0].numero == "B010-000045" and registros[1].fecha_emision == date(2026, 11, 18)
    motivos = {e["fila"]: e["motivo"] for e in datos["errores"]}
    assert motivos[4] == "No hay un cliente con ese DNI"
    assert motivos[5] == "El dato tipo debe ser Boleta o Factura"
    assert motivos[6] == "La fecha debe ser AAAA-MM-DD o DD/MM/AAAA"
    assert cliente_api.auditoria[-1]["accion"] == "Importación de comprobantes"
    assert "2 registrados (+42 puntos)" in cliente_api.auditoria[-1]["detalle"]


def test_importacion_de_comprobantes_sin_columna(cliente_api, registros):
    r = _subir(cliente_api, "dni,tipo,numero,total\n74125896,Boleta,B010-1,10\n")
    assert r.status_code == 422 and r.json()["detail"] == "Falta la columna fecha_emision"
    assert registros == []


@pytest.mark.parametrize("perfil", ["servicio", "marketing", "cliente"])
def test_importacion_de_comprobantes_sin_permiso(cliente_api, registros, perfil):
    assert _subir(cliente_api, "dni,tipo,numero,fecha_emision,total\n", perfil=perfil).status_code == 403


# ---------------------------------------------------------------- comprobantes de la caja


@pytest.fixture
def caja(monkeypatch):
    monkeypatch.setattr(obtener_configuracion(), "CLAVE_API_EXTERNA", CLAVE)
    return {"X-API-Key": CLAVE}


CUERPO_CAJA = {
    "dni": "74125896",
    "tipo": "Boleta",
    "numero": "B010-000045",
    "fecha_emision": "2026-11-18",
    "total": 120,
}


def test_caja_registra_comprobante(cliente_api, caja, registros):
    r = cliente_api.post("/api/v1/externo/comprobantes", json=CUERPO_CAJA, headers=caja)
    assert r.status_code == 201
    assert r.json() == {"id_comprobante": 101, "puntos": 12, "saldo": 500}
    registro = cliente_api.auditoria[-1]
    assert registro["accion"] == "Registro de comprobante" and registro["actor"] == "Sistema externo (caja)"
    assert registro["id_entidad"] == "Boleta B010-000045"


def test_caja_sin_clave(cliente_api, caja, registros):
    r = cliente_api.post("/api/v1/externo/comprobantes", json=CUERPO_CAJA, headers={"X-API-Key": "otra"})
    assert r.status_code == 401 and registros == []


def test_caja_dni_inexistente(cliente_api, caja, registros):
    r = cliente_api.post("/api/v1/externo/comprobantes", json={**CUERPO_CAJA, "dni": "00000000"}, headers=caja)
    assert r.status_code == 404 and r.json()["detail"] == "No hay un cliente con ese DNI"


# ---------------------------------------------------------------- reportes en CSV

FILA_CLIENTE = {"posicion": 1, "id_cliente": 1, "nombres": "Carlos", "apellidos": "Ramirez", "id_segmento": 3,
                "segmento": "Oro", "visitas": 12, "puntos": 600, "id_juego": 1, "juego": "Ruleta",
                "gasto": Decimal("2500.00"), "total": 1}  # fmt: skip


@pytest.fixture
def reportes(monkeypatch):
    recibido: dict = {}

    def clientes_activos(_c, desde, hasta, id_segmento, id_juego, pagina, tamano):
        recibido.update(pagina=pagina, tamano=tamano, id_segmento=id_segmento)
        return [dict(FILA_CLIENTE)]

    monkeypatch.setattr(repositorio_reportes, "clientes_activos", clientes_activos)
    return recibido


def _csv(r) -> list[str]:
    return r.content.decode("utf-8-sig").splitlines()


def test_csv_de_clientes_sin_gasto(cliente_api, reportes):
    r = cliente_api.get("/api/v1/reportes/clientes-activos/csv?id_segmento=3", headers=cabecera("desarrollo"))
    assert r.status_code == 200 and r.headers["content-type"].startswith("text/csv")
    assert "clientes_activos_" in r.headers["content-disposition"]
    lineas = _csv(r)
    assert lineas[0] == "posicion,nombres,apellidos,segmento,visitas,puntos,juego"
    assert lineas[1] == "1,Carlos,Ramirez,Oro,12,600,Ruleta"
    assert reportes == {"pagina": 1, "tamano": 5000, "id_segmento": 3}
    assert cliente_api.auditoria[-1]["accion"] == "Descarga de reporte"


def test_csv_de_clientes_con_gasto_para_el_administrador(cliente_api, reportes):
    lineas = _csv(cliente_api.get("/api/v1/reportes/clientes-activos/csv", headers=cabecera("admin")))
    assert lineas[0].endswith(",gasto") and lineas[1].endswith(",2500.00")


def test_csv_de_promociones(cliente_api, monkeypatch):
    fila = {"id_promocion": 1, "codigo": "CAMP01", "nombre": "=HYPERLINK(1)", "estado": "Suspendida",
            "fecha_inicio": date(2026, 1, 1), "fecha_fin": date(2026, 2, 1), "puntos_requeridos": 100, "cupos": 10,
            "segmentos": "Oro", "canjes_periodo": 2, "puntos_canjeados": 200, "cupos_usados": 2,
            "porcentaje_uso": Decimal("20.0"), "total": 1}  # fmt: skip
    monkeypatch.setattr(repositorio_reportes, "promociones", lambda *_a: [fila])
    r = cliente_api.get("/api/v1/reportes/promociones/csv?estado=Suspendida", headers=cabecera("marketing"))
    assert r.status_code == 200
    lineas = _csv(r)
    assert lineas[0].startswith("codigo,nombre,estado")
    assert "'=HYPERLINK(1)" in lineas[1]  # las fórmulas se neutralizan


def test_csv_sin_permiso(cliente_api, reportes):
    assert cliente_api.get("/api/v1/reportes/clientes-activos/csv", headers=cabecera("servicio")).status_code == 403


def test_motivos_de_formato_en_espanol(cliente_api, registros):
    csv = "dni,tipo,numero,fecha_emision,total\n74125896,Boleta,B010-1,2026-11-18,abc\n74125896,Boleta,B010-2,ayer,10\n"
    motivos = [e["motivo"] for e in _subir(cliente_api, csv).json()["errores"]]
    assert motivos == [
        "El dato total debe ser un número",
        "El dato fecha_emision debe ser una fecha AAAA-MM-DD o DD/MM/AAAA",
    ]
