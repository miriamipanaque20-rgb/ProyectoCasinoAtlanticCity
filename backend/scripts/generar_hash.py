"""Genera el hash bcrypt de una contraseña, con el mismo costo que usa el backend.

Uso:
    python scripts/generar_hash.py            # pide la contraseña sin mostrarla
    python scripts/generar_hash.py "Demo2026!"

Sirve para preparar datos de prueba (database/seeds). Nunca guardes
contraseñas reales en el repositorio.
"""

import getpass
import sys

import bcrypt

COSTO_BCRYPT = 12


def generar_hash(password: str) -> str:
    return bcrypt.hashpw(password.encode("utf-8"), bcrypt.gensalt(rounds=COSTO_BCRYPT)).decode("ascii")


if __name__ == "__main__":
    pwd = sys.argv[1] if len(sys.argv) > 1 else getpass.getpass("Contraseña: ")
    print(generar_hash(pwd))
