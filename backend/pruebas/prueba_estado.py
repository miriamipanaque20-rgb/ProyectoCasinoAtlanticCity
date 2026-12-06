"""Ruta que indica si el servicio está funcionando."""


def test_estado_responde_ok(cliente_api):
    respuesta = cliente_api.get("/api/v1/health")
    assert respuesta.status_code == 200
    assert respuesta.json() == {"status": "ok"}
