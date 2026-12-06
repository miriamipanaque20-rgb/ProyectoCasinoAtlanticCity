"""Recorrido de atención e integración contra la base real (LocalDB con los datos demo).

Cubre comentarios, avisos y reapertura de un caso, la importación de comprobantes, el comprobante enviado por la
caja y la descarga de reportes en CSV.
ESCRIBE en la base de desarrollo: crea un caso y comprobantes con números aleatorios para poder repetirse.
Para volver a los datos demo limpios: .\\database\\desplegar_local.ps1 -Recrear
Se omite si la base no está disponible.
"""

import random
from datetime import date

import pyodbc
import pytest
from fastapi.testclient import TestClient

from aplicacion.nucleo.configuracion import obtener_configuracion
from aplicacion.principal import app


def _base_disponible() -> bool:
    try:
        pyodbc.connect(obtener_configuracion().cadena_conexion, timeout=3).close()
        return True
    except pyodbc.Error:
        return False


pytestmark = pytest.mark.skipif(not _base_disponible(), reason="Base ATLANTIC_CITY no disponible")
DEMO = "Demo2026!"
CLAVE = "clave-de-integracion-para-pruebas"


def _token(respuesta) -> dict[str, str]:
    assert respuesta.status_code == 200, respuesta.text
    return {"Authorization": f"Bearer {respuesta.json()['access_token']}"}


def test_atencion_e_integracion_contra_la_base(monkeypatch):
    monkeypatch.setattr(obtener_configuracion(), "CLAVE_API_EXTERNA", CLAVE)
    caja = {"X-API-Key": CLAVE}
    with TestClient(app) as http:
        ids = {g["nombre"]: g["id_gerencia"] for g in http.get("/api/v1/catalogos/gerencias").json()}

        def empleado(gerencia, codigo):
            return _token(
                http.post(
                    "/api/v1/auth/login-empleado",
                    json={"id_gerencia": ids[gerencia], "codigo_empleado": codigo, "password": DEMO},
                )
            )

        carlos = _token(
            http.post("/api/v1/auth/login-cliente", json={"correo": "cliente1@atlanticcity.pe", "password": DEMO})
        )
        sc = empleado("Servicio al Cliente", "EMP002")
        operaciones = empleado("Operaciones", "EMP001")
        desarrollo = empleado("Desarrollo de Negocios", "EMP004")

        # ---- Caso: comentario del cliente, comentario y resolución de Servicio al Cliente, reapertura
        categoria = http.get("/api/v1/catalogos/categorias-caso", headers=carlos).json()[0]["id_categoria"]
        r = http.post(
            "/api/v1/mi/casos",
            headers=carlos,
            data={"tipo": "Problema", "id_categoria": str(categoria), "asunto": "Integración", "descripcion": "Prueba"},
        )
        assert r.status_code == 201, r.text
        id_caso, numero = r.json()["id_incidencia"], r.json()["numero_caso"]

        r = http.post(f"/api/v1/mi/casos/{id_caso}/comentarios", headers=carlos, json={"comentario": "Más datos"})
        assert r.status_code == 200 and r.json()["historial"][-1]["es_cliente"] is True
        r = http.post(f"/api/v1/casos/{id_caso}/comentarios", headers=sc, json={"comentario": "Lo revisamos"})
        assert r.status_code == 200
        r = http.patch(f"/api/v1/casos/{id_caso}/estado", headers=sc, json={"estado": "Resuelta", "respuesta": "Listo"})
        assert r.status_code == 200, r.text
        avisos = http.get("/api/v1/mi/notificaciones", headers=carlos).json()["items"]
        del_caso = [a["mensaje"] for a in avisos if a["id_incidencia"] == id_caso]
        assert f"Tu caso {numero} se resolvió. Revisa la respuesta" in del_caso
        assert f"Servicio al Cliente comentó tu caso {numero}" in del_caso
        r = http.post(f"/api/v1/mi/casos/{id_caso}/comentarios", headers=carlos, json={"comentario": "Gracias"})
        assert r.status_code == 409
        r = http.post(f"/api/v1/mi/casos/{id_caso}/reabrir", headers=carlos, json={"motivo": "Volvió a ocurrir"})
        assert r.status_code == 200 and r.json()["estado"] == "Pendiente"
        assert r.json()["respuesta_solucion"] == "Listo"

        # ---- Importación de comprobantes por CSV
        sufijo = random.randint(10_000_000, 99_999_999)
        hoy = date.today().strftime("%d/%m/%Y")
        csv = (
            "dni,tipo,numero,fecha_emision,total\n"
            f"74125896,Boleta,B901-{sufijo},{hoy},250\n"
            f"00000000,Boleta,B902-{sufijo},{hoy},250\n"
        )
        r = http.post(
            "/api/v1/automatizacion/importaciones/comprobantes",
            headers=operaciones,
            files={"archivo": ("comprobantes.csv", csv.encode("utf-8"), "text/csv")},
        )
        assert r.status_code == 200, r.text
        assert r.json()["registrados"] == 1 and r.json()["puntos"] == 25 and r.json()["rechazados"] == 1

        # ---- Comprobante enviado por la caja
        r = http.post(
            "/api/v1/externo/comprobantes",
            headers=caja,
            json={"dni": "74125896", "tipo": "Boleta", "numero": f"B903-{sufijo}",
                  "fecha_emision": date.today().isoformat(), "total": 120},
        )  # fmt: skip
        assert r.status_code == 201 and r.json()["puntos"] == 12
        r = http.post(
            "/api/v1/externo/comprobantes",
            headers=caja,
            json={"dni": "74125896", "tipo": "Boleta", "numero": f"B903-{sufijo}",
                  "fecha_emision": date.today().isoformat(), "total": 120},
        )  # fmt: skip
        assert r.status_code == 409

        # ---- Reportes en CSV
        r = http.get("/api/v1/reportes/clientes-activos/csv", headers=desarrollo)
        assert r.status_code == 200
        lineas = r.content.decode("utf-8-sig").splitlines()
        assert lineas[0] == "posicion,nombres,apellidos,segmento,visitas,puntos,juego" and len(lineas) > 1
        r = http.get("/api/v1/reportes/promociones/csv", headers=desarrollo)
        assert r.status_code == 200 and r.content.decode("utf-8-sig").startswith("codigo,nombre,estado")
