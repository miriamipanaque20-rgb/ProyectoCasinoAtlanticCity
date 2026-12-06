"""Registro y atención de casos (quejas, solicitudes y problemas) y sus archivos adjuntos."""

import json
from datetime import datetime

import pytest

from aplicacion.repositorios import casos as repositorio_casos
from aplicacion.servicios import archivos
from pruebas.utilidades import cabecera, error_sql

PDF = b"%PDF-1.7\n contenido de prueba"
PNG = b"\x89PNG\r\n\x1a\n" + b"\x00" * 32
JPG = b"\xff\xd8\xff\xe0" + b"\x00" * 32
EXE = b"MZ\x90\x00 ejecutable"
FORM = {"tipo": "Solicitud", "id_categoria": "2", "asunto": "Consulta sobre puntos", "descripcion": "No veo mis puntos"}

DETALLE = {
    "id_incidencia": 44,
    "numero_caso": "AC-1044",
    "tipo": "Solicitud",
    "id_categoria": 2,
    "categoria": "Problemas con puntos",
    "asunto": "Consulta sobre puntos",
    "descripcion": "No veo mis puntos",
    "estado": "Pendiente",
    "respuesta_solucion": None,
    "fecha_registro": datetime(2026, 11, 19, 10),
    "fecha_cierre": None,
    "id_cliente": 1,
    "cliente": "Carlos Ramirez Torres",
    "dni_cliente": "74125896",
    "id_responsable": None,
    "responsable": None,
}
FILA_LISTA = {
    k: DETALLE[k]
    for k in ("id_incidencia", "numero_caso", "tipo", "categoria", "asunto", "estado", "fecha_registro", "fecha_cierre")
}


@pytest.fixture
def entorno(monkeypatch, tmp_path):
    """Repositorio de casos simulado y carpeta temporal de adjuntos."""
    monkeypatch.setattr(archivos, "carpeta", lambda: tmp_path)
    estado = {"registros": [], "cambios": [], "listar": [], "error": None, "adjunto_ruta": "a1.pdf"}

    def registrar(_c, **kw):
        estado["registros"].append(kw)
        if estado["error"]:
            raise estado["error"]
        return {"id_incidencia": 44, "numero_caso": "AC-1044"}

    def cambiar_estado(_c, id_incidencia, **kw):
        estado["cambios"].append((id_incidencia, kw))
        if estado["error"]:
            raise estado["error"]

    def obtener_detalle(_c, id_incidencia, id_cliente=None):
        if id_incidencia != 44 or (id_cliente is not None and id_cliente != 1):
            return None
        return dict(DETALLE)

    def listar(_c, **kw):
        estado["listar"].append(kw)
        return [{**FILA_LISTA, "id_cliente": 1, "cliente": "Carlos Ramirez Torres", "responsable": None, "total": 1}]

    monkeypatch.setattr(repositorio_casos, "registrar", registrar)
    monkeypatch.setattr(repositorio_casos, "cambiar_estado", cambiar_estado)
    monkeypatch.setattr(repositorio_casos, "obtener_detalle", obtener_detalle)
    monkeypatch.setattr(repositorio_casos, "listar", listar)
    monkeypatch.setattr(repositorio_casos, "listar_por_cliente", lambda _c, i, p, n: [{**FILA_LISTA, "total": 1}])
    monkeypatch.setattr(
        repositorio_casos,
        "obtener_historial",
        lambda _c, i: [
            {
                "id_historial": 1,
                "estado_anterior": None,
                "estado_nuevo": "Pendiente",
                "comentario": "Caso registrado",
                "fecha_cambio": datetime(2026, 11, 19, 10),
                "empleado": None,
            }
        ],
    )
    monkeypatch.setattr(
        repositorio_casos,
        "listar_adjuntos",
        lambda _c, i: [
            {
                "id_adjunto": 9,
                "nombre_archivo": "comprobante-visita.pdf",
                "tipo_archivo": "PDF",
                "fecha_carga": datetime(2026, 11, 19, 10),
            }
        ],
    )
    monkeypatch.setattr(
        repositorio_casos,
        "obtener_resumen",
        lambda _c: {"casos_abiertos": 2, "resueltos_mes": 3, "horas_promedio": 2.4},
    )
    monkeypatch.setattr(
        repositorio_casos,
        "obtener_adjunto",
        lambda _c, i: (
            {
                "id_adjunto": 9,
                "id_incidencia": 44,
                "id_cliente": 1,
                "nombre_archivo": "comprobante-visita.pdf",
                "tipo_archivo": "PDF",
                "ruta_url": estado["adjunto_ruta"],
            }
            if i == 9
            else None
        ),
    )
    estado["carpeta"] = tmp_path
    return estado


def _archivos(*pares):
    return [("archivos", (nombre, contenido)) for nombre, contenido in pares]


# ------------------------------------------------------------------ 6.1 registro con adjuntos


def test_cliente_registra_caso_con_dos_adjuntos(cliente_api, entorno):
    r = cliente_api.post(
        "/api/v1/mi/casos",
        data=FORM,
        files=_archivos(("comprobante.pdf", PDF), ("foto.png", PNG)),
        headers=cabecera("cliente"),
    )
    assert r.status_code == 201 and r.json() == {"id_incidencia": 44, "numero_caso": "AC-1044"}
    registro = entorno["registros"][0]
    assert registro["id_cliente"] == 1  # el cliente sale de la sesión
    adjuntos = json.loads(registro["adjuntos_json"])
    assert [(a["nombre"], a["tipo"]) for a in adjuntos] == [("comprobante.pdf", "PDF"), ("foto.png", "PNG")]
    assert (entorno["carpeta"] / adjuntos[0]["ruta"]).read_bytes() == PDF


def test_caso_sin_adjuntos(cliente_api, entorno):
    r = cliente_api.post("/api/v1/mi/casos", data=FORM, headers=cabecera("cliente"))
    assert r.status_code == 201 and entorno["registros"][0]["adjuntos_json"] is None


def test_mas_de_tres_archivos(cliente_api, entorno):
    r = cliente_api.post(
        "/api/v1/mi/casos",
        data=FORM,
        files=_archivos(*[(f"{i}.pdf", PDF) for i in range(4)]),
        headers=cabecera("cliente"),
    )
    assert r.status_code == 422 and r.json()["detail"] == "Se admiten como máximo 3 archivos por caso"
    assert entorno["registros"] == [] and list(entorno["carpeta"].iterdir()) == []


def test_archivo_de_mas_de_5_mb(cliente_api, entorno):
    grande = PDF + b"0" * (5 * 1024 * 1024)
    r = cliente_api.post(
        "/api/v1/mi/casos", data=FORM, files=_archivos(("grande.pdf", grande)), headers=cabecera("cliente")
    )
    assert r.status_code == 422 and r.json()["detail"] == "El archivo «grande.pdf» supera el máximo de 5 MB"


def test_ejecutable_renombrado_como_pdf(cliente_api, entorno):
    r = cliente_api.post(
        "/api/v1/mi/casos", data=FORM, files=_archivos(("comprobante.pdf", EXE)), headers=cabecera("cliente")
    )
    assert r.status_code == 422 and r.json()["detail"] == "El archivo «comprobante.pdf» no es PDF, JPG o PNG"
    assert entorno["registros"] == []


def test_un_archivo_invalido_rechaza_todo_el_caso(cliente_api, entorno):
    r = cliente_api.post(
        "/api/v1/mi/casos", data=FORM, files=_archivos(("ok.pdf", PDF), ("malo.pdf", EXE)), headers=cabecera("cliente")
    )
    assert r.status_code == 422 and "malo.pdf" in r.json()["detail"]
    assert entorno["registros"] == [] and list(entorno["carpeta"].iterdir()) == []


def test_extension_jpeg_se_acepta_como_jpg(cliente_api, entorno):
    r = cliente_api.post(
        "/api/v1/mi/casos", data=FORM, files=_archivos(("foto.jpeg", JPG)), headers=cabecera("cliente")
    )
    assert r.status_code == 201
    assert json.loads(entorno["registros"][0]["adjuntos_json"])[0]["tipo"] == "JPG"


def test_si_la_base_rechaza_el_caso_se_borran_los_archivos(cliente_api, entorno):
    entorno["error"] = error_sql("El asunto es obligatorio", 50304)
    r = cliente_api.post(
        "/api/v1/mi/casos",
        data={**FORM, "asunto": "   "},
        files=_archivos(("ok.pdf", PDF)),
        headers=cabecera("cliente"),
    )
    assert r.status_code == 422 and r.json()["detail"] == "El asunto es obligatorio"
    assert list(entorno["carpeta"].iterdir()) == []


def test_tipo_de_caso_no_valido(cliente_api, entorno):
    r = cliente_api.post("/api/v1/mi/casos", data={**FORM, "tipo": "Reclamo"}, headers=cabecera("cliente"))
    assert r.status_code == 422 and entorno["registros"] == []


def test_campo_obligatorio_vacio(cliente_api, entorno):
    r = cliente_api.post("/api/v1/mi/casos", data={**FORM, "asunto": ""}, headers=cabecera("cliente"))
    assert r.status_code == 422 and r.json()["errores"][0]["campo"] == "asunto"


def test_servicio_al_cliente_registra_a_nombre_de_un_cliente(cliente_api, entorno):
    r = cliente_api.post(
        "/api/v1/casos", data={**FORM, "id_cliente": "1", "tipo": "Queja"}, headers=cabecera("servicio")
    )
    assert r.status_code == 201 and entorno["registros"][0]["id_cliente"] == 1


def test_otra_gerencia_no_registra_casos(cliente_api, entorno):
    r = cliente_api.post("/api/v1/casos", data={**FORM, "id_cliente": "1"}, headers=cabecera("marketing"))
    assert r.status_code == 403


# ------------------------------------------------------------------ 6.2 consulta y atención


def test_mis_casos(cliente_api, entorno):
    r = cliente_api.get("/api/v1/mi/casos", headers=cabecera("cliente"))
    assert r.status_code == 200 and r.json()["items"][0]["numero_caso"] == "AC-1044"


def test_detalle_de_mi_caso_con_historial_y_adjuntos(cliente_api, entorno):
    r = cliente_api.get("/api/v1/mi/casos/44", headers=cabecera("cliente"))
    assert r.status_code == 200
    cuerpo = r.json()
    assert cuerpo["historial"][0]["comentario"] == "Caso registrado"
    assert cuerpo["adjuntos"][0]["nombre_archivo"] == "comprobante-visita.pdf"
    assert cuerpo["dni_cliente"] == "74125896"  # el cliente ve sus propios datos


def test_caso_ajeno_se_comporta_como_inexistente(cliente_api, entorno):
    r = cliente_api.get("/api/v1/mi/casos/44", headers=cabecera("cliente2"))
    assert r.status_code == 404 and r.json()["detail"] == "Caso no encontrado"


def test_bandeja_con_filtros(cliente_api, entorno):
    r = cliente_api.get(
        "/api/v1/casos", params={"estado": "Pendiente", "texto": "AC-10", "pagina": 2}, headers=cabecera("servicio")
    )
    assert r.status_code == 200 and r.json()["total"] == 1
    assert entorno["listar"][0] == {
        "estado": "Pendiente",
        "tipo": None,
        "id_categoria": None,
        "texto": "AC-10",
        "pagina": 2,
        "tamano": 20,
    }


def test_detalle_para_servicio_al_cliente_enmascara_el_dni(cliente_api, entorno):
    r = cliente_api.get("/api/v1/casos/44", headers=cabecera("servicio"))
    assert r.status_code == 200 and r.json()["dni_cliente"] == "****5896"


def test_tomar_un_caso_deja_al_empleado_como_responsable(cliente_api, entorno):
    r = cliente_api.patch(
        "/api/v1/casos/44/estado",
        json={"estado": "En proceso", "comentario": "Revisando"},
        headers=cabecera("servicio"),
    )
    assert r.status_code == 200
    assert entorno["cambios"][0] == (
        44,
        {"estado_nuevo": "En proceso", "id_empleado": 2, "respuesta": None, "comentario": "Revisando"},
    )


def test_el_administrador_cambia_estado_sin_ser_responsable(cliente_api, entorno):
    cliente_api.patch(
        "/api/v1/casos/44/estado", json={"estado": "Resuelta", "respuesta": "Listo"}, headers=cabecera("admin")
    )
    assert entorno["cambios"][0][1]["id_empleado"] is None


@pytest.mark.parametrize(
    ("mensaje", "codigo", "estado_http"),
    [
        ("Cambio de estado no permitido: En proceso a Pendiente", 50310, 422),
        ("La solución es obligatoria para resolver el caso", 50311, 422),
        ("El caso ya está resuelto y no puede cambiar de estado", 50309, 409),
        ("Caso no encontrado", 50308, 404),
    ],
)
def test_reglas_del_cambio_de_estado(cliente_api, entorno, mensaje, codigo, estado_http):
    entorno["error"] = error_sql(mensaje, codigo)
    r = cliente_api.patch("/api/v1/casos/44/estado", json={"estado": "Pendiente"}, headers=cabecera("servicio"))
    assert r.status_code == estado_http and r.json()["detail"] == mensaje


def test_estado_no_valido(cliente_api, entorno):
    r = cliente_api.patch("/api/v1/casos/44/estado", json={"estado": "Cerrada"}, headers=cabecera("servicio"))
    assert r.status_code == 422 and entorno["cambios"] == []


def test_resumen_de_servicio_al_cliente(cliente_api, entorno):
    r = cliente_api.get("/api/v1/casos/resumen", headers=cabecera("servicio"))
    assert r.status_code == 200
    cuerpo = r.json()
    assert (cuerpo["casos_abiertos"], cuerpo["resueltos_mes"], cuerpo["horas_promedio"]) == (2, 3, 2.4)
    assert len(cuerpo["recientes"]) == 1 and entorno["listar"][0]["tamano"] == 5


def test_el_cliente_no_usa_la_bandeja(cliente_api, entorno):
    assert cliente_api.get("/api/v1/casos", headers=cabecera("cliente")).status_code == 403
    assert (
        cliente_api.patch(
            "/api/v1/casos/44/estado", json={"estado": "Resuelta"}, headers=cabecera("cliente")
        ).status_code
        == 403
    )


def test_casos_de_un_cliente_para_servicio_al_cliente(cliente_api, entorno):
    r = cliente_api.get("/api/v1/clientes/1/casos", headers=cabecera("servicio"))
    assert r.status_code == 200 and r.json()["items"][0]["numero_caso"] == "AC-1044"


# ------------------------------------------------------------------ 6.3 descarga protegida


@pytest.mark.parametrize("perfil", ["cliente", "servicio", "admin"])
def test_descarga_permitida(cliente_api, entorno, perfil):
    (entorno["carpeta"] / "a1.pdf").write_bytes(PDF)
    r = cliente_api.get("/api/v1/adjuntos/9", headers=cabecera(perfil))
    assert r.status_code == 200 and r.content == PDF
    assert r.headers["content-type"] == "application/pdf"
    assert "comprobante-visita.pdf" in r.headers["content-disposition"]


@pytest.mark.parametrize("perfil", ["cliente2", "marketing"])
def test_otros_usuarios_no_ven_el_adjunto(cliente_api, entorno, perfil):
    (entorno["carpeta"] / "a1.pdf").write_bytes(PDF)
    r = cliente_api.get("/api/v1/adjuntos/9", headers=cabecera(perfil))
    assert r.status_code == 404 and r.json()["detail"] == "Adjunto no encontrado"


def test_adjunto_sin_archivo_en_disco(cliente_api, entorno):
    assert cliente_api.get("/api/v1/adjuntos/9", headers=cabecera("cliente")).status_code == 404


def test_ruta_que_intenta_salir_de_la_carpeta(cliente_api, entorno, tmp_path):
    (tmp_path.parent / "secreto.pdf").write_bytes(PDF)
    entorno["adjunto_ruta"] = "../secreto.pdf"
    assert cliente_api.get("/api/v1/adjuntos/9", headers=cabecera("admin")).status_code == 404


def test_descarga_sin_sesion(cliente_api, entorno):
    assert cliente_api.get("/api/v1/adjuntos/9").status_code == 401
