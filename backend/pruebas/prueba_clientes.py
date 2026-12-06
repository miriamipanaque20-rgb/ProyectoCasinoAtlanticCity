"""Gestión de clientes por Servicio al Cliente: búsqueda, registro, perfil y visitas."""

from datetime import date, datetime

import bcrypt
import pytest

from aplicacion.repositorios import clientes as repositorio_clientes
from pruebas.utilidades import cabecera, error_sql

PERFIL = {
    "id_cliente": 10,
    "dni": "70000001",
    "nombres": "Ana",
    "apellidos": "Prueba",
    "telefono": "999000111",
    "correo": "ana@correo.pe",
    "fecha_registro": date(2026, 11, 19),
    "id_usuario": 20,
    "estado": "Activo",
    "segmento": "Bronce",
    "saldo": 100,
    "id_referente": 1,
    "dni_referente": "74125896",
    "nombre_referente": "Carlos Ramirez Torres",
}
NUEVO = {
    "dni": "70000001",
    "nombres": "Ana",
    "apellidos": "Prueba",
    "telefono": "999000111",
    "correo": "Ana@Correo.pe",
    "password": "Clave2026",
    "dni_referente": "74125896",
    "consentimiento": True,
}


@pytest.fixture
def repo(monkeypatch):
    """Repositorio de clientes simulado; guarda las llamadas para inspeccionarlas."""
    estado = {"llamadas": [], "perfiles": {10: dict(PERFIL)}, "error": None}

    def registrar(_c, **kw):
        estado["llamadas"].append(("registrar", kw))
        if estado["error"]:
            raise estado["error"]
        return {"id_cliente": 10, "id_usuario": 20}

    def actualizar(_c, id_cliente, **kw):
        estado["llamadas"].append(("actualizar", id_cliente, kw))
        if estado["error"]:
            raise estado["error"]
        estado["perfiles"][id_cliente].update(kw)

    monkeypatch.setattr(repositorio_clientes, "registrar", registrar)
    monkeypatch.setattr(repositorio_clientes, "actualizar", actualizar)
    monkeypatch.setattr(repositorio_clientes, "obtener_perfil", lambda _c, i: estado["perfiles"].get(i))
    monkeypatch.setattr(
        repositorio_clientes,
        "buscar",
        lambda _c, t, p, n: [
            {
                **{
                    k: PERFIL[k]
                    for k in (
                        "id_cliente",
                        "dni",
                        "nombres",
                        "apellidos",
                        "telefono",
                        "correo",
                        "fecha_registro",
                        "estado",
                        "segmento",
                        "saldo",
                    )
                },
                "total": 1,
            }
        ],
    )

    def registrar_visita(_c, id_cliente, id_empleado, id_juego):
        estado["llamadas"].append(("visita", id_cliente, id_empleado, id_juego))
        if id_cliente not in estado["perfiles"]:
            raise error_sql("Cliente no encontrado", 50201)
        return {"id_visita": 7, "puntos_otorgados": 50, "id_referente": 1, "puntos_referente": 200}

    monkeypatch.setattr(repositorio_clientes, "registrar_visita", registrar_visita)
    monkeypatch.setattr(
        repositorio_clientes,
        "listar_visitas",
        lambda _c, i, p, n: [
            {
                "id_visita": 7,
                "fecha_visita": datetime(2026, 11, 19, 20, 15),
                "estado": "Finalizada",
                "juego": "Ruleta",
                "empleado": "Lucia Castillo Vega",
                "total": 1,
            }
        ],
    )
    return estado


def test_registro_exitoso(cliente_api, repo):
    r = cliente_api.post("/api/v1/clientes", json=NUEVO, headers=cabecera("servicio"))
    assert r.status_code == 201
    assert r.json()["segmento"] == "Bronce" and r.json()["saldo"] == 100
    _, datos = repo["llamadas"][0]
    assert datos["correo"] == "ana@correo.pe"
    assert datos["dni_referente"] == "74125896"
    assert datos["password_hash"] != "Clave2026" and bcrypt.checkpw(b"Clave2026", datos["password_hash"].encode())


@pytest.mark.parametrize("password", ["corta1", "solo-letras", "1234567890"])
def test_contrasena_inicial_debil(cliente_api, repo, password):
    r = cliente_api.post("/api/v1/clientes", json={**NUEVO, "password": password}, headers=cabecera("servicio"))
    assert r.status_code == 422
    assert r.json()["detail"] == "La contraseña inicial debe tener al menos 8 caracteres y combinar letras y números"
    assert repo["llamadas"] == []


@pytest.mark.parametrize(
    ("mensaje", "codigo", "estado_http"),
    [
        ("Ya existe un cliente con ese DNI", 50101, 409),
        ("Ese correo ya está registrado", 50102, 409),
        ("No existe un cliente con el DNI del referente", 50103, 422),
    ],
)
def test_errores_de_registro(cliente_api, repo, mensaje, codigo, estado_http):
    repo["error"] = error_sql(mensaje, codigo)
    r = cliente_api.post("/api/v1/clientes", json=NUEVO, headers=cabecera("servicio"))
    assert r.status_code == estado_http
    assert r.json() == {"detail": mensaje, "codigo": codigo}


def test_actualizar_telefono(cliente_api, repo):
    datos = {"nombres": "Ana", "apellidos": "Prueba", "telefono": "988777666", "correo": "ana@correo.pe"}
    r = cliente_api.put("/api/v1/clientes/10", json=datos, headers=cabecera("admin"))
    assert r.status_code == 200 and r.json()["telefono"] == "988777666"


def test_actualizar_no_acepta_cambiar_dni(cliente_api, repo):
    datos = {
        "nombres": "Ana",
        "apellidos": "Prueba",
        "telefono": "988777666",
        "correo": "ana@correo.pe",
        "dni": "11111111",
    }
    cliente_api.put("/api/v1/clientes/10", json=datos, headers=cabecera("servicio"))
    assert "dni" not in repo["llamadas"][0][2]


def test_busqueda_enmascara_para_servicio_al_cliente(cliente_api, repo):
    r = cliente_api.get("/api/v1/clientes", params={"texto": "Prueba"}, headers=cabecera("servicio"))
    assert r.status_code == 200
    cuerpo = r.json()
    assert cuerpo["total"] == 1 and cuerpo["pagina"] == 1
    assert cuerpo["items"][0]["dni"] == "****0001" and cuerpo["items"][0]["telefono"] == "****0111"


def test_perfil_completo_para_el_administrador(cliente_api, repo):
    r = cliente_api.get("/api/v1/clientes/10", headers=cabecera("admin"))
    assert r.json()["dni"] == "70000001" and r.json()["dni_referente"] == "74125896"


def test_perfil_enmascarado_para_servicio_al_cliente(cliente_api, repo):
    r = cliente_api.get("/api/v1/clientes/10", headers=cabecera("servicio"))
    assert r.json()["dni"] == "****0001" and r.json()["dni_referente"] == "****5896"
    assert r.json()["nombre_referente"] == "Carlos Ramirez Torres"


def test_perfil_inexistente(cliente_api, repo):
    assert cliente_api.get("/api/v1/clientes/999", headers=cabecera("servicio")).status_code == 404


@pytest.mark.parametrize("perfil", ["marketing", "cliente"])
def test_otros_perfiles_no_gestionan_clientes(cliente_api, repo, perfil):
    assert cliente_api.get("/api/v1/clientes", headers=cabecera(perfil)).status_code == 403
    assert cliente_api.post("/api/v1/clientes", json=NUEVO, headers=cabecera(perfil)).status_code == 403


def test_registrar_visita_con_juego(cliente_api, repo):
    r = cliente_api.post("/api/v1/clientes/10/visitas", json={"id_juego": 1}, headers=cabecera("servicio"))
    assert r.status_code == 201
    assert r.json() == {"id_visita": 7, "puntos_otorgados": 50, "puntos_referente": 200}
    assert repo["llamadas"][-1] == ("visita", 10, 2, 1)  # queda el empleado de la sesión


def test_visita_registrada_por_administrador_no_tiene_empleado(cliente_api, repo):
    cliente_api.post("/api/v1/clientes/10/visitas", json={}, headers=cabecera("admin"))
    assert repo["llamadas"][-1] == ("visita", 10, None, None)


def test_visita_de_cliente_inexistente(cliente_api, repo):
    r = cliente_api.post("/api/v1/clientes/999/visitas", json={}, headers=cabecera("servicio"))
    assert r.status_code == 404


def test_historial_de_visitas(cliente_api, repo):
    r = cliente_api.get("/api/v1/clientes/10/visitas", headers=cabecera("servicio"))
    assert r.status_code == 200 and r.json()["items"][0]["juego"] == "Ruleta"
