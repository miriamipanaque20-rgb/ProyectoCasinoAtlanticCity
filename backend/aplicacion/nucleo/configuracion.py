"""Configuración del backend. Se lee solo de variables de entorno (archivo .env)."""

from functools import lru_cache
from pathlib import Path

from pydantic_settings import BaseSettings, SettingsConfigDict

BACKEND_DIR = Path(__file__).resolve().parents[2]


class Configuracion(BaseSettings):
    model_config = SettingsConfigDict(env_file=BACKEND_DIR / ".env", env_file_encoding="utf-8", extra="ignore")

    ENV: str = "dev"  # dev | prod
    APP_NAME: str = "Atlantic City API"
    API_PREFIX: str = "/api/v1"

    DB_SERVER: str = r"(localdb)\MSSQLLocalDB"
    DB_NAME: str = "ATLANTIC_CITY"
    DB_USER: str = ""
    DB_PASSWORD: str = ""
    DB_DRIVER: str = "ODBC Driver 18 for SQL Server"

    SECRET_KEY: str = ""
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 60

    CORS_ORIGINS: list[str] = ["http://localhost:4200"]
    STORAGE_DIR: str = "almacenamiento/adjuntos"

    # Tarea diaria (segmentación y estados de promociones). En producción, activarla en un solo proceso.
    TAREAS_PROGRAMADAS: bool = True
    INTERVALO_TAREAS_SEGUNDOS: int = 3600

    # Clave de los sistemas externos (caja) para validar códigos de canje. Vacía: integración desactivada.
    CLAVE_API_EXTERNA: str = ""

    @property
    def es_produccion(self) -> bool:
        return self.ENV.lower() == "prod"

    @property
    def cadena_conexion(self) -> str:
        partes = [
            f"DRIVER={{{self.DB_DRIVER}}}",
            f"SERVER={self.DB_SERVER}",
            f"DATABASE={self.DB_NAME}",
        ]
        if self.DB_USER:
            partes += [f"UID={self.DB_USER}", f"PWD={self.DB_PASSWORD}"]
        else:
            partes.append("Trusted_Connection=yes")  # autenticación de Windows (LocalDB)
        # En desarrollo local el certificado del servidor no es de confianza
        partes.append("Encrypt=yes" if self.es_produccion else "Encrypt=no")
        return ";".join(partes) + ";"

    @property
    def ruta_adjuntos(self) -> Path:
        ruta = Path(self.STORAGE_DIR)
        return ruta if ruta.is_absolute() else BACKEND_DIR / ruta


@lru_cache
def obtener_configuracion() -> Configuracion:
    return Configuracion()
