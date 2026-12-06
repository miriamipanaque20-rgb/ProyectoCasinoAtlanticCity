"""Validación y almacenamiento de adjuntos (RF07, Anexo 6.4)."""

import json
import uuid
from dataclasses import dataclass
from pathlib import Path, PurePath

from fastapi import UploadFile

from aplicacion.nucleo.configuracion import obtener_configuracion
from aplicacion.nucleo.errores import ErrorNegocio

MAX_ARCHIVOS = 3  # Anexo 6.4
MAX_BYTES = 5 * 1024 * 1024  # 5 MB, Anexo 6.4

# Firma (primeros bytes) de cada formato permitido -> (tipo, extensión)
_FIRMAS = (
    (b"%PDF-", ("PDF", "pdf")),
    (b"\xff\xd8\xff", ("JPG", "jpg")),
    (b"\x89PNG\r\n\x1a\n", ("PNG", "png")),
)
TIPOS_MIME = {"PDF": "application/pdf", "JPG": "image/jpeg", "PNG": "image/png"}


@dataclass
class ArchivoValidado:
    nombre: str
    tipo: str
    extension: str
    contenido: bytes


def _error(mensaje: str, codigo: int = 50403) -> ErrorNegocio:
    return ErrorNegocio(codigo, mensaje, 422)


def detectar_tipo(contenido: bytes) -> tuple[str, str] | None:
    for firma, tipo in _FIRMAS:
        if contenido.startswith(firma):
            return tipo
    return None


async def validar(archivos: list[UploadFile]) -> list[ArchivoValidado]:
    """Valida cantidad, tamaño y tipo real de los archivos. Si uno falla, falla todo el registro."""
    archivos = [a for a in archivos if a.filename]
    if len(archivos) > MAX_ARCHIVOS:
        raise _error("Se admiten como máximo 3 archivos por caso", 50402)

    validados = []
    for archivo in archivos:
        nombre = PurePath(archivo.filename.replace("\\", "/")).name[:255] or "archivo"
        contenido = await archivo.read(MAX_BYTES + 1)
        if len(contenido) > MAX_BYTES:
            raise _error(f"El archivo «{nombre}» supera el máximo de 5 MB", 50404)
        if not contenido:
            raise _error(f"El archivo «{nombre}» está vacío", 50405)
        tipo = detectar_tipo(contenido)
        if tipo is None:
            raise _error(f"El archivo «{nombre}» no es PDF, JPG o PNG", 50403)
        validados.append(ArchivoValidado(nombre=nombre, tipo=tipo[0], extension=tipo[1], contenido=contenido))
    return validados


def carpeta() -> Path:
    ruta = obtener_configuracion().ruta_adjuntos
    ruta.mkdir(parents=True, exist_ok=True)
    return ruta


def guardar(validados: list[ArchivoValidado]) -> tuple[str | None, list[Path]]:
    """Guarda los archivos con nombre aleatorio. Devuelve el JSON para el procedimiento y las rutas escritas."""
    if not validados:
        return None, []
    destino = carpeta()
    escritos, registro = [], []
    try:
        for a in validados:
            nombre_disco = f"{uuid.uuid4().hex}.{a.extension}"
            ruta = destino / nombre_disco
            ruta.write_bytes(a.contenido)
            escritos.append(ruta)
            registro.append({"nombre": a.nombre, "tipo": a.tipo, "ruta": nombre_disco})
    except OSError:
        borrar(escritos)
        raise
    return json.dumps(registro, ensure_ascii=False), escritos


def borrar(rutas: list[Path]) -> None:
    for ruta in rutas:
        ruta.unlink(missing_ok=True)


def ruta_segura(ruta_relativa: str) -> Path | None:
    """Resuelve la ruta guardada en la base dentro de la carpeta de adjuntos (evita salir de ella)."""
    base = carpeta().resolve()
    ruta = (base / ruta_relativa).resolve()
    if not ruta.is_relative_to(base) or not ruta.is_file():
        return None
    return ruta
