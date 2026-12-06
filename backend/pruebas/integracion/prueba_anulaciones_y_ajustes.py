"""Recorrido de correcciones y promociones contra la base real (LocalDB con los datos demo).

Cubre la anulación de comprobantes, el ajuste de puntos, una promoción para Restaurante con tope dirigida a
Ruleta, su suspensión (el código emitido sigue sirviendo en la caja) y su reactivación.
ESCRIBE en la base de desarrollo: crea un cliente y una promoción con datos aleatorios para poder repetirse.
Para volver a los datos demo limpios: .\\database\\desplegar_local.ps1 -Recrear
Se omite si la base no está disponible.
"""

import random
from datetime import date, timedelta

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


def test_correcciones_y_promociones_contra_la_base(monkeypatch):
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

        def cliente(correo, password=DEMO):
            return _token(http.post("/api/v1/auth/login-cliente", json={"correo": correo, "password": password}))

        sc = empleado("Servicio al Cliente", "EMP002")
        marketing = empleado("Marketing", "EMP003")
        admin = cliente("admin@atlanticcity.pe")
        carlos = cliente("cliente1@atlanticcity.pe")

        # ---- Anulación de un comprobante de un cliente nuevo
        sufijo = random.randint(1_000_000, 9_999_999)
        r = http.post(
            "/api/v1/clientes",
            headers=sc,
            json={"dni": f"5{sufijo}", "nombres": "Anula", "apellidos": "Integracion", "telefono": "999000000",
                  "correo": f"anula{sufijo}@correo.pe", "password": "Inicial2026", "consentimiento": True},
        )  # fmt: skip
        assert r.status_code == 201, r.text
        id_cliente = r.json()["id_cliente"]
        numero = f"B{sufijo % 1000:03d}-{sufijo}"
        r = http.post(
            f"/api/v1/clientes/{id_cliente}/comprobantes",
            headers=sc,
            json={"tipo": "Boleta", "numero": numero, "fecha_emision": date.today().isoformat(), "total": 300},
        )
        assert r.status_code == 201, r.text
        id_comprobante = r.json()["id_comprobante"]
        saldo = r.json()["saldo"]

        url = f"/api/v1/clientes/{id_cliente}/comprobantes/{id_comprobante}/anular"
        r = http.post(url, headers=sc, json={"motivo": "Monto mal digitado"})
        assert r.status_code == 200, r.text
        assert r.json()["puntos_descontados"] == 30 and r.json()["saldo"] == saldo - 30
        assert http.post(url, headers=sc, json={"motivo": "Otra vez"}).status_code == 409
        fila = http.get(f"/api/v1/clientes/{id_cliente}/comprobantes", headers=sc).json()[0]
        assert fila["estado"] == "Anulado" and fila["motivo_anulacion"] == "Monto mal digitado"

        # ---- Ajuste de puntos (solo el Administrador; el saldo no queda negativo)
        url = f"/api/v1/clientes/{id_cliente}/puntos/ajustes"
        assert http.post(url, headers=sc, json={"puntos": 40, "motivo": "X"}).status_code == 403
        r = http.post(url, headers=admin, json={"puntos": 40, "motivo": "Visita no registrada"})
        assert r.status_code == 200 and r.json()["saldo"] == saldo - 30 + 40
        r = http.post(url, headers=admin, json={"puntos": -10000, "motivo": "Demasiado"})
        assert r.status_code == 422 and "no alcanza" in r.json()["detail"]

        # ---- Promoción para Restaurante con tope, dirigida a Ruleta (Carlos es Oro con afinidad Ruleta)
        segmentos = {
            s["segmento"]: s["id_segmento"]
            for s in http.get("/api/v1/marketing/segmentos", headers=marketing).json()["segmentos"]
        }
        juegos = {j["nombre"]: j["id_juego"] for j in http.get("/api/v1/catalogos/juegos", headers=marketing).json()}
        hoy = date.today()
        r = http.post(
            "/api/v1/promociones",
            headers=marketing,
            json={"codigo": f"RES{sufijo % 100000}", "nombre": f"Cena Ruleta {sufijo}", "descripcion": "Integración",
                  "descuento": 20, "puntos_requeridos": 0, "cupos": 5, "fecha_inicio": hoy.isoformat(),
                  "fecha_fin": (hoy + timedelta(days=10)).isoformat(), "segmentos": [segmentos["Oro"]],
                  "aplica_a": "Restaurante", "tope_descuento": 50, "id_juego": juegos["Ruleta"]},
        )  # fmt: skip
        assert r.status_code == 201, r.text
        id_promocion = r.json()["id_promocion"]
        assert r.json()["juego"] == "Ruleta" and r.json()["aplica_a"] == "Restaurante"
        r = http.post(f"/api/v1/promociones/{id_promocion}/aprobar", headers=admin)
        assert r.status_code == 200 and r.json()["estado"] == "Activa"

        tarjeta = next(p for p in http.get("/api/v1/mi/promociones", headers=carlos).json()
                       if p["id_promocion"] == id_promocion)  # fmt: skip
        assert tarjeta["aplica_a"] == "Restaurante" and tarjeta["tope_descuento"] == 50 and tarjeta["juego"] == "Ruleta"
        r = http.post(f"/api/v1/mi/promociones/{id_promocion}/canje", headers=carlos)
        assert r.status_code == 200, r.text
        codigo = r.json()["codigo"]
        assert r.json()["aplica_a"] == "Restaurante" and r.json()["tope_descuento"] == 50

        # ---- Suspensión: deja de mostrarse, avisa a Carlos y el código emitido sigue sirviendo
        r = http.post(f"/api/v1/promociones/{id_promocion}/suspender", headers=marketing,
                      json={"motivo": "Descuento mal configurado"})  # fmt: skip
        assert r.status_code == 200 and r.json()["estado"] == "Suspendida" and r.json()["avisos"] >= 1
        assert all(p["id_promocion"] != id_promocion for p in http.get("/api/v1/mi/promociones", headers=carlos).json())
        avisos = http.get("/api/v1/mi/notificaciones", headers=carlos).json()["items"]
        assert any(f"Cena Ruleta {sufijo} se suspendió" in a["mensaje"] for a in avisos)

        consulta = http.get(f"/api/v1/externo/codigos/{codigo}", headers=caja).json()
        assert consulta["estado_codigo"] == "Disponible" and consulta["aplica_a"] == "Restaurante"
        assert consulta["tope_descuento"] == 50
        r = http.post(f"/api/v1/externo/codigos/{codigo}/uso", headers=caja, json={"referencia": "Ticket INT-1"})
        assert r.status_code == 200 and r.json()["estado_codigo"] == "Usado"

        # ---- Reactivación (solo el Administrador)
        assert http.post(f"/api/v1/promociones/{id_promocion}/reactivar", headers=marketing).status_code == 403
        r = http.post(f"/api/v1/promociones/{id_promocion}/reactivar", headers=admin)
        assert r.status_code == 200 and r.json()["estado"] == "Activa"
        # Se deja suspendida para no alterar las promociones de la demostración
        http.post(f"/api/v1/promociones/{id_promocion}/suspender", headers=admin, json={"motivo": "Fin de la prueba"})

        acciones = {a["accion"] for a in http.get("/api/v1/admin/auditoria", headers=admin).json()["items"]}
        assert {"Anulación de comprobante", "Ajuste de puntos", "Suspensión de promoción",
                "Reactivación de promoción"} <= acciones  # fmt: skip
