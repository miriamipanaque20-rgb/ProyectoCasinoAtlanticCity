"""Comprobantes de consumo, puntos por consumo, activación de clientes, archivos CSV,
reporte de clientes activos y permisos de esas pantallas. Usa repositorios simulados."""

import csv
import io
from datetime import date, timedelta
from decimal import Decimal

import pytest

from aplicacion.repositorios import (
    automatizacion as repositorio_automatizacion,
)
from aplicacion.repositorios import (
    clientes as repositorio_clientes,
)
from aplicacion.repositorios import (
    comprobantes as repositorio_comprobantes,
)
from aplicacion.repositorios import (
    reportes as repositorio_reportes,
)
from pruebas.utilidades import cabecera, error_sql

HOY = date.today()


# ---------------------------------------------------------------- control de acceso
@pytest.mark.parametrize(
    ("perfil", "ruta", "esperado"),
    [
        ("desarrollo", "/api/v1/reportes/clientes-activos", 200),
        ("marketing", "/api/v1/reportes/clientes-activos", 200),
        ("admin", "/api/v1/reportes/clientes-activos", 200),
        ("operaciones", "/api/v1/reportes/clientes-activos", 403),
        ("servicio", "/api/v1/reportes/clientes-activos", 403),
        ("cliente", "/api/v1/reportes/clientes-activos", 403),
        ("operaciones", "/api/v1/automatizacion/exportaciones/promociones", 200),
        ("ti", "/api/v1/automatizacion/exportaciones/promociones", 200),
        ("admin", "/api/v1/automatizacion/exportaciones/promociones", 200),
        ("desarrollo", "/api/v1/automatizacion/exportaciones/promociones", 403),
        ("rrhh", "/api/v1/automatizacion/exportaciones/promociones", 403),
        ("marketing", "/api/v1/automatizacion/exportaciones/promociones", 403),
        ("desarrollo", "/api/v1/marketing/segmentos", 403),
        ("operaciones", "/api/v1/marketing/segmentos", 403),
        ("desarrollo", "/api/v1/clientes", 403),
        ("marketing", "/api/v1/clientes/1/comprobantes", 403),
        ("ti", "/api/v1/clientes/1/comprobantes", 403),
    ],
)
def test_cada_gerencia_ve_solo_sus_modulos(cliente_api, monkeypatch, perfil, ruta, esperado):
    monkeypatch.setattr(repositorio_reportes, "clientes_activos", lambda *a: [])
    monkeypatch.setattr(repositorio_automatizacion, "exportar_promociones", lambda _c: [])
    monkeypatch.setattr(repositorio_comprobantes, "listar_por_cliente", lambda _c, _i: [])
    assert cliente_api.get(ruta, headers=cabecera(perfil)).status_code == esperado


def test_rrhh_no_importa_archivos(cliente_api):
    archivos = {"archivo": ("c.csv", b"dni,nombres,apellidos,telefono,correo\n", "text/csv")}
    r = cliente_api.post("/api/v1/automatizacion/importaciones", files=archivos, headers=cabecera("rrhh"))
    assert r.status_code == 403


# ---------------------------------------------------------------- comprobantes y puntos por consumo
COMPROBANTE = {"tipo": "Boleta", "numero": "b001-000123", "fecha_emision": HOY.isoformat(), "total": "255.90"}


@pytest.fixture
def comprobantes(monkeypatch):
    llamadas = []

    def registrar(_c, id_cliente, **datos):
        llamadas.append((id_cliente, datos))
        return {"id_comprobante": 9, "puntos": int(datos["total"] // 10), "saldo": 695}

    monkeypatch.setattr(repositorio_comprobantes, "registrar", registrar)
    return llamadas


def test_registrar_comprobante_abona_puntos(cliente_api, comprobantes):
    r = cliente_api.post("/api/v1/clientes/1/comprobantes", json=COMPROBANTE, headers=cabecera("servicio"))
    assert r.status_code == 201
    assert r.json() == {"id_comprobante": 9, "puntos": 25, "saldo": 695}
    _, datos = comprobantes[0]
    assert datos["numero"] == "B001-000123" and datos["total"] == Decimal("255.90")


@pytest.mark.parametrize(
    ("cambio", "mensaje"),
    [
        ({"fecha_emision": (HOY + timedelta(days=1)).isoformat()}, "La fecha de emisión no puede ser posterior a hoy"),
        ({"total": "0"}, "El total debe ser mayor que cero"),
        ({"numero": "B1-12"}, "El número debe tener el formato serie-correlativo, por ejemplo B001-000123"),
    ],
)
def test_comprobante_invalido_no_llega_a_la_base(cliente_api, comprobantes, cambio, mensaje):
    r = cliente_api.post(
        "/api/v1/clientes/1/comprobantes", json={**COMPROBANTE, **cambio}, headers=cabecera("servicio")
    )
    assert r.status_code == 422 and r.json()["detail"] == mensaje
    assert comprobantes == []


def test_comprobante_repetido_da_409(cliente_api, monkeypatch):
    def repetido(*_a, **_k):
        raise error_sql("Ese comprobante ya está registrado", 50901)

    monkeypatch.setattr(repositorio_comprobantes, "registrar", repetido)
    r = cliente_api.post("/api/v1/clientes/1/comprobantes", json=COMPROBANTE, headers=cabecera("admin"))
    assert r.status_code == 409 and r.json()["detail"] == "Ese comprobante ya está registrado"


def test_lista_de_comprobantes_con_puntos(cliente_api, monkeypatch):
    fila = {
        "id_comprobante": 9,
        "tipo": "Boleta",
        "numero": "B001-000123",
        "fecha_emision": HOY,
        "total": Decimal("255.90"),
        "puntos": 25,
    }
    monkeypatch.setattr(repositorio_comprobantes, "listar_por_cliente", lambda _c, _i: [fila])
    r = cliente_api.get("/api/v1/clientes/1/comprobantes", headers=cabecera("servicio"))
    assert r.status_code == 200 and r.json()[0]["puntos"] == 25


# ---------------------------------------------------------------- activación
PERFIL = {
    "id_cliente": 5,
    "dni": "40111222",
    "nombres": "Rosa",
    "apellidos": "Vega",
    "telefono": "987111222",
    "correo": "rosa@correo.pe",
    "fecha_registro": HOY,
    "id_usuario": 10,
    "estado": "Activo",
    "segmento": "Bronce",
    "saldo": 100,
    "id_referente": None,
    "dni_referente": None,
    "nombre_referente": None,
}


def test_activar_cliente_importado(cliente_api, monkeypatch):
    hashes = []
    monkeypatch.setattr(repositorio_clientes, "activar", lambda _c, _i, h: hashes.append(h))
    monkeypatch.setattr(repositorio_clientes, "obtener_perfil", lambda _c, _i: dict(PERFIL))
    r = cliente_api.post("/api/v1/clientes/5/activar", json={"password": "Sala2026"}, headers=cabecera("servicio"))
    assert r.status_code == 200 and r.json()["estado"] == "Activo"
    assert hashes[0].startswith("$2") and "Sala2026" not in hashes[0]


def test_activar_con_contrasena_debil(cliente_api, monkeypatch):
    monkeypatch.setattr(repositorio_clientes, "activar", lambda *_a: pytest.fail("no debe llamar a la base"))
    r = cliente_api.post("/api/v1/clientes/5/activar", json={"password": "abc"}, headers=cabecera("servicio"))
    assert r.status_code == 422 and "8 caracteres" in r.json()["detail"]


def test_activar_cliente_ya_activo_da_409(cliente_api, monkeypatch):
    def ya_activo(*_a):
        raise error_sql("El cliente ya tiene acceso al portal", 50105)

    monkeypatch.setattr(repositorio_clientes, "activar", ya_activo)
    r = cliente_api.post("/api/v1/clientes/1/activar", json={"password": "Sala2026"}, headers=cabecera("servicio"))
    assert r.status_code == 409


# ---------------------------------------------------------------- importación
ENCABEZADO = "dni,nombres,apellidos,telefono,correo\n"


@pytest.fixture
def importacion(monkeypatch):
    llamadas = []

    def importar_fila(_c, **datos):
        llamadas.append(datos)
        if datos["correo"] == "cliente2@atlanticcity.pe":
            raise error_sql("Ese correo ya está registrado", 50102)
        return {"resultado": "Actualizado" if datos["dni"] == "74125896" else "Creado", "id_cliente": 1}

    monkeypatch.setattr(repositorio_clientes, "importar_fila", importar_fila)
    return llamadas


def _subir(cliente_api, contenido: bytes | str, nombre="clientes.csv", perfil="operaciones"):
    datos = contenido.encode("utf-8") if isinstance(contenido, str) else contenido
    return cliente_api.post(
        "/api/v1/automatizacion/importaciones",
        files={"archivo": (nombre, datos, "text/csv")},
        headers=cabecera(perfil),
    )


def test_importacion_con_errores_resume_cada_fila(cliente_api, importacion):
    contenido = (
        ENCABEZADO
        + "40111222,Rosa,Vega,987111222,rosa@correo.pe\n"
        + "74125896,Carlos,Ramirez,999000111,cliente1@atlanticcity.pe\n"
        + "40999888,Ana,Diaz,987000000,cliente2@atlanticcity.pe\n"
        + "123,Luis,Paz,987000001,luis@correo.pe\n"
        + "40111222,Rosa,Vega,987111222,rosa2@correo.pe\n"
        + "40555666,,Soto,987000002,soto@correo.pe\n"
    )
    r = _subir(cliente_api, contenido)
    assert r.status_code == 200
    resumen = r.json()
    assert resumen["filas_leidas"] == 6 and resumen["creados"] == 1 and resumen["actualizados"] == 1
    assert resumen["rechazados"] == 4
    assert [(e["fila"], e["motivo"]) for e in resumen["errores"]] == [
        (4, "Ese correo ya está registrado"),
        (5, "El DNI debe tener entre 8 y 15 letras o números"),
        (6, "El DNI está repetido en el archivo"),
        (7, "Falta el dato nombres"),
    ]
    assert len(importacion) == 3


def test_columnas_en_otro_orden_y_punto_y_coma_con_bom(cliente_api, importacion):
    contenido = "﻿Correo;DNI;Nombres;Apellidos;Telefono\r\nrosa@correo.pe;40111222;Rosa;Vega;987111222\r\n"
    r = _subir(cliente_api, contenido.encode("utf-8"), perfil="ti")
    assert r.status_code == 200 and r.json()["creados"] == 1
    assert importacion[0]["dni"] == "40111222" and importacion[0]["correo"] == "rosa@correo.pe"


@pytest.mark.parametrize(
    ("contenido", "nombre", "mensaje"),
    [
        ("dni,nombres,apellidos,correo\n1,2,3,4\n", "c.csv", "Falta la columna telefono"),
        ("dni,nombres\n", "c.csv", "Faltan las columnas apellidos, telefono, correo"),
        (ENCABEZADO, "c.xlsx", "El archivo debe ser CSV (.csv)"),
        (
            "dni,nombres\n".encode("latin-1") + "Peña".encode("latin-1"),
            "c.csv",
            "El archivo debe estar guardado como «CSV UTF-8»",
        ),
        (b"x" * (1024 * 1024 + 1), "c.csv", "El archivo supera el límite de 1 MB"),
        (ENCABEZADO + "40111222,R,V,987111222,r@c.pe\n" * 5001, "c.csv", "El archivo supera el máximo de 5,000 filas"),
    ],
)
def test_archivo_invalido_se_rechaza_completo(cliente_api, importacion, contenido, nombre, mensaje):
    r = _subir(cliente_api, contenido, nombre)
    assert r.status_code == 422 and r.json()["detail"] == mensaje
    assert importacion == []


# ---------------------------------------------------------------- exportación
CLIENTE_EXPORT = {
    "dni": "74125896",
    "nombres": "Carlos",
    "apellidos": "=HYPERLINK(1)",
    "telefono": "987654321",
    "correo": "cliente1@atlanticcity.pe",
    "segmento": "Oro",
    "fecha_registro": date(2026, 1, 15),
    "saldo_puntos": 670,
}


def _leer(r) -> list[dict[str, str]]:
    assert r.content.startswith("﻿".encode())
    return list(csv.DictReader(io.StringIO(r.content.decode("utf-8-sig"))))


def test_exportacion_de_clientes_enmascarada_para_operaciones(cliente_api, monkeypatch):
    monkeypatch.setattr(repositorio_automatizacion, "exportar_clientes", lambda _c: [dict(CLIENTE_EXPORT)])
    r = cliente_api.get("/api/v1/automatizacion/exportaciones/clientes", headers=cabecera("operaciones"))
    assert r.status_code == 200 and r.headers["content-type"].startswith("text/csv")
    assert 'filename="clientes_' in r.headers["content-disposition"]
    fila = _leer(r)[0]
    assert fila["dni"] == "****5896" and fila["telefono"] == "****4321"
    assert fila["segmento"] == "Oro" and fila["saldo_puntos"] == "670" and fila["fecha_registro"] == "2026-01-15"
    assert fila["apellidos"] == "'=HYPERLINK(1)"


def test_exportacion_de_clientes_completa_para_el_administrador(cliente_api, monkeypatch):
    monkeypatch.setattr(repositorio_automatizacion, "exportar_clientes", lambda _c: [dict(CLIENTE_EXPORT)])
    fila = _leer(cliente_api.get("/api/v1/automatizacion/exportaciones/clientes", headers=cabecera("admin")))[0]
    assert fila["dni"] == "74125896" and fila["telefono"] == "987654321"


def test_exportacion_de_promociones(cliente_api, monkeypatch):
    promo = {
        "codigo": "PROMO004",
        "nombre": "Noche de ruleta VIP",
        "estado": "Borrador",
        "descuento": Decimal("20.00"),
        "puntos_requeridos": 300,
        "cupos": 50,
        "cupos_disponibles": 50,
        "fecha_inicio": HOY,
        "fecha_fin": HOY,
        "segmentos": "Oro|VIP",
    }
    monkeypatch.setattr(repositorio_automatizacion, "exportar_promociones", lambda _c: [promo])
    fila = _leer(cliente_api.get("/api/v1/automatizacion/exportaciones/promociones", headers=cabecera("ti")))[0]
    assert fila["segmentos"] == "Oro|VIP" and fila["cupos_disponibles"] == "50"


# ---------------------------------------------------------------- reporte
FILA_REPORTE = {
    "posicion": 1,
    "id_cliente": 1,
    "nombres": "Carlos",
    "apellidos": "Ramirez Torres",
    "id_segmento": 3,
    "segmento": "Oro",
    "visitas": 12,
    "puntos": 500,
    "id_juego": 1,
    "juego": "Ruleta",
    "gasto": Decimal("255.90"),
    "total": 1,
}


@pytest.fixture
def reporte(monkeypatch):
    llamadas = []

    def consultar(_c, desde, hasta, id_segmento, id_juego, pagina, tamano):
        llamadas.append((desde, hasta, id_segmento, id_juego, pagina, tamano))
        return [dict(FILA_REPORTE)]

    monkeypatch.setattr(repositorio_reportes, "clientes_activos", consultar)
    return llamadas


def test_reporte_sin_gasto_para_desarrollo_de_negocios(cliente_api, reporte):
    r = cliente_api.get("/api/v1/reportes/clientes-activos", headers=cabecera("desarrollo"))
    assert r.status_code == 200
    item = r.json()["items"][0]
    assert "gasto" not in item and "dni" not in item and "telefono" not in item
    assert item["juego"] == "Ruleta" and item["posicion"] == 1
    assert reporte[0][:2] == (HOY - timedelta(days=90), HOY)


def test_reporte_con_gasto_para_el_administrador(cliente_api, reporte):
    r = cliente_api.get(
        "/api/v1/reportes/clientes-activos?id_segmento=3&id_juego=1&pagina=2", headers=cabecera("admin")
    )
    assert r.json()["items"][0]["gasto"] == "255.90"
    assert reporte[0][2:5] == (3, 1, 2)


@pytest.mark.parametrize(
    ("desde", "hasta", "mensaje"),
    [
        ("2026-06-10", "2026-06-01", "La fecha inicial no puede ser posterior a la final"),
        ("2025-01-01", "2026-01-02", "El periodo no puede superar 366 días"),
    ],
)
def test_periodo_invalido_no_consulta(cliente_api, reporte, desde, hasta, mensaje):
    r = cliente_api.get(f"/api/v1/reportes/clientes-activos?desde={desde}&hasta={hasta}", headers=cabecera("marketing"))
    assert r.status_code == 422 and r.json()["detail"] == mensaje
    assert reporte == []
