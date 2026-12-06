from collections.abc import Callable
from typing import Any

from aplicacion.esquemas.comun import Pagina


def paginar(
    filas: list[dict[str, Any]],
    pagina: int,
    tamano: int,
    transformar: Callable[[dict[str, Any]], dict[str, Any]] = lambda f: f,
) -> Pagina[dict]:
    """Arma una página a partir de filas que traen la columna `total` (COUNT(*) OVER ())."""
    total = filas[0]["total"] if filas else 0
    items = [transformar({k: v for k, v in f.items() if k != "total"}) for f in filas]
    return Pagina[dict](items=items, total=total, pagina=pagina, tamano=tamano)
