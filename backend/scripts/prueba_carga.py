"""Prueba de carga del piloto (RNF03).

Usuarios virtuales concurrentes repiten los recorridos más frecuentes durante un tiempo fijo y se mide cada petición.
Solo usa la biblioteca estándar. El backend y la base deben estar en ejecución.

Uso (desde backend/):
    .venv\\Scripts\\python scripts\\prueba_carga.py                       # 25 usuarios, 60 s
    .venv\\Scripts\\python scripts\\prueba_carga.py --usuarios 50 --duracion 120 --salida informe.md

Criterios del piloto: p95 < 1 s en las consultas del portal, p95 < 3 s en los reportes y 0 errores.
Termina con código 1 si no se cumplen.
"""

import argparse
import http.cliente_api
import json
import random
import statistics
import sys
import threading
import time
import urllib.parse
import urllib.request
from collections import Counter, defaultdict
from concurrent.futures import ThreadPoolExecutor
from datetime import date, datetime, timedelta

PASSWORD = "Demo2026!"
LIMITE_PORTAL = 1.0  # segundos, p95
LIMITE_REPORTES = 3.0
hoy = date.today()
hace_90 = hoy - timedelta(days=90)

# Recorridos (método, ruta, nombre para el informe). Los reportes tienen un límite propio.
RECORRIDOS: dict[str, list[tuple[str, str]]] = {
    "cliente": [
        ("GET", "/mi/inicio"),
        ("GET", "/mi/promociones"),
        ("GET", "/mi/puntos/movimientos?pagina=1&tamano=20"),
        ("GET", "/mi/notificaciones/no-leidas"),
        ("GET", "/mi/canjes"),
        ("GET", "/mi/casos?pagina=1&tamano=20"),
    ],
    "servicio": [
        ("GET", "/casos/resumen"),
        ("GET", "/casos?pagina=1&tamano=20"),
        ("GET", "/clientes?texto=a"),
        ("GET", "/clientes/1"),
        ("GET", "/clientes/1/comprobantes"),
    ],
    "reportes": [
        ("GET", f"/reportes/clientes-activos?desde={hace_90}&hasta={hoy}&pagina=1&tamano=20"),
        ("GET", f"/reportes/promociones?desde={hace_90}&hasta={hoy}&pagina=1&tamano=20"),
        ("GET", "/marketing/segmentos"),
    ],
}
PESOS = {"cliente": 0.60, "servicio": 0.25, "reportes": 0.15}


def _peticion(base: str, metodo: str, ruta: str, token: str | None = None, cuerpo: dict | None = None):
    """Petición suelta (para iniciar sesión)."""
    datos = json.dumps(cuerpo).encode() if cuerpo is not None else None
    req = urllib.request.Request(base + ruta, data=datos, method=metodo)
    req.add_header("Content-Type", "application/json")
    if token:
        req.add_header("Authorization", f"Bearer {token}")
    with urllib.request.urlopen(req, timeout=30) as resp:
        return resp.status, resp.read()


class Navegador:
    """Una conexión persistente por usuario virtual, como un navegador (keep-alive).

    Abrir una conexión TCP por petición agota los puertos del equipo que genera la carga (WinError 10048) y mide
    algo que un usuario real no hace.
    """

    def __init__(self, base: str, token: str):
        partes = urllib.parse.urlsplit(base)
        self.host, self.prefijo, self.token = partes.netloc, partes.path, token
        self.conexion: http.cliente_api.HTTPConnection | None = None

    def get(self, ruta: str) -> int:
        for intento in range(2):  # si el servidor cerró la conexión inactiva, se reabre una vez
            if self.conexion is None:
                self.conexion = http.cliente_api.HTTPConnection(self.host, timeout=30)
            try:
                self.conexion.request("GET", self.prefijo + ruta, headers={"Authorization": f"Bearer {self.token}"})
                respuesta = self.conexion.getresponse()
                respuesta.read()
                return respuesta.status
            except (http.cliente_api.RemoteDisconnected, ConnectionError):
                self.conexion.close()
                self.conexion = None
                if intento:
                    raise
        raise RuntimeError("inalcanzable")

    def cerrar(self) -> None:
        if self.conexion:
            self.conexion.close()


def iniciar_sesiones(base: str) -> dict[str, str]:
    """Un token por perfil: el ingreso no forma parte de la medición (y así no se activa el bloqueo por intentos)."""
    _, cuerpo = _peticion(base, "GET", "/catalogos/gerencias")
    gerencias = {g["nombre"]: g["id_gerencia"] for g in json.loads(cuerpo)}

    def empleado(gerencia: str, codigo: str) -> str:
        datos = {"id_gerencia": gerencias[gerencia], "codigo_empleado": codigo, "password": PASSWORD}
        return json.loads(_peticion(base, "POST", "/auth/login-empleado", cuerpo=datos)[1])["access_token"]

    def cliente(correo: str) -> str:
        datos = {"correo": correo, "password": PASSWORD}
        return json.loads(_peticion(base, "POST", "/auth/login-cliente", cuerpo=datos)[1])["access_token"]

    return {
        "cliente": cliente("cliente1@atlanticcity.pe"),
        "servicio": empleado("Servicio al Cliente", "EMP002"),
        "reportes": empleado("Marketing", "EMP003"),
    }


def ejecutar(base: str, usuarios: int, duracion: int, semilla: int) -> tuple[dict, float]:
    tokens = iniciar_sesiones(base)
    tiempos: dict[str, list[float]] = defaultdict(list)
    errores: dict[str, int] = defaultdict(int)
    causas: Counter[str] = Counter()
    candado = threading.Lock()
    fin = time.perf_counter() + duracion

    def usuario_virtual(n: int) -> None:
        azar = random.Random(semilla + n)
        navegadores = {perfil: Navegador(base, token) for perfil, token in tokens.items()}
        try:
            recorrer(azar, navegadores)
        finally:
            for nav in navegadores.values():
                nav.cerrar()

    def recorrer(azar: random.Random, navegadores: dict[str, Navegador]) -> None:
        while time.perf_counter() < fin:
            perfil = azar.choices(list(PESOS), weights=list(PESOS.values()))[0]
            for metodo, ruta in RECORRIDOS[perfil]:
                if time.perf_counter() >= fin:
                    return
                nombre = f"{metodo} {ruta.split('?')[0]}"
                inicio = time.perf_counter()
                try:
                    estado = navegadores[perfil].get(ruta)
                    ok = estado < 400
                    causa = None if ok else f"HTTP {estado}"
                except (OSError, http.cliente_api.HTTPException) as exc:
                    ok, causa = False, f"{type(exc).__name__}: {exc}"
                transcurrido = time.perf_counter() - inicio
                with candado:
                    tiempos[nombre].append(transcurrido)
                    if not ok:
                        errores[nombre] += 1
                        causas[causa or "respuesta con error"] += 1
                time.sleep(azar.uniform(0.1, 0.5))  # tiempo de lectura entre clics

    inicio = time.perf_counter()
    with ThreadPoolExecutor(max_workers=usuarios) as grupo:
        list(grupo.map(usuario_virtual, range(usuarios)))
    total = time.perf_counter() - inicio
    resultados = {k: {"tiempos": v, "errores": errores[k]} for k, v in tiempos.items()}
    return {"endpoints": resultados, "causas": causas}, total


def percentil(valores: list[float], p: float) -> float:
    ordenados = sorted(valores)
    if len(ordenados) == 1:
        return ordenados[0]
    return statistics.quantiles(ordenados, n=100, method="inclusive")[int(p) - 1]


def informe(medicion: dict, total: float, usuarios: int, duracion: int) -> tuple[str, bool]:
    resultados, causas = medicion["endpoints"], medicion["causas"]
    filas, cumple = [], True
    peticiones = sum(len(r["tiempos"]) for r in resultados.values())
    errores = sum(r["errores"] for r in resultados.values())
    for nombre in sorted(resultados):
        t = resultados[nombre]["tiempos"]
        limite = LIMITE_REPORTES if "/reportes/" in nombre else LIMITE_PORTAL
        p50, p95, maximo = percentil(t, 50), percentil(t, 95), max(t)
        ok = p95 < limite and resultados[nombre]["errores"] == 0
        cumple &= ok
        filas.append(
            f"| `{nombre}` | {len(t)} | {p50 * 1000:.0f} | {p95 * 1000:.0f} | {maximo * 1000:.0f} | "
            f"{resultados[nombre]['errores']} | {limite:.0f} s | {'Sí' if ok else 'No'} |"
        )
    todos = [x for r in resultados.values() for x in r["tiempos"]]
    texto = "\n".join(
        [
            f"Fecha: {datetime.now():%d/%m/%Y %H:%M}. Usuarios simultáneos: {usuarios}. Duración: {duracion} s.",
            f"Peticiones: {peticiones} ({peticiones / total:.1f} por segundo). Errores: {errores}. "
            f"p50 general: {percentil(todos, 50) * 1000:.0f} ms. p95 general: {percentil(todos, 95) * 1000:.0f} ms.",
            "",
            "| Endpoint | Peticiones | p50 (ms) | p95 (ms) | Máximo (ms) | Errores | Límite p95 | Cumple |",
            "|---|---:|---:|---:|---:|---:|---|---|",
            *filas,
            "",
            *(
                [f"Causas de los errores: {', '.join(f'{c} ({n})' for c, n in causas.most_common(5))}.", ""]
                if causas
                else []
            ),
            f"Resultado: {'CUMPLE' if cumple else 'NO CUMPLE'} los criterios del piloto.",
        ]
    )
    return texto, cumple


def main() -> int:
    args = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    # 127.0.0.1 y no localhost: en Windows, localhost intenta IPv6 primero y suma unos 2 s a cada conexión
    args.add_argument("--url", default="http://127.0.0.1:8000/api/v1")
    args.add_argument("--usuarios", type=int, default=25)
    args.add_argument("--duracion", type=int, default=60, help="segundos")
    args.add_argument("--semilla", type=int, default=2026)
    args.add_argument("--salida", help="archivo Markdown donde guardar el informe")
    opciones = args.parse_args()
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")  # la consola de Windows usa cp1252

    print(f"Prueba de carga: {opciones.usuarios} usuarios durante {opciones.duracion} s contra {opciones.url}")
    resultados, total = ejecutar(opciones.url, opciones.usuarios, opciones.duracion, opciones.semilla)
    texto, cumple = informe(resultados, total, opciones.usuarios, opciones.duracion)
    print(texto)
    if opciones.salida:
        with open(opciones.salida, "w", encoding="utf-8") as f:
            f.write(texto + "\n")
    return 0 if cumple else 1


if __name__ == "__main__":
    raise SystemExit(main())
