"""Importación de clientes y comprobantes y exportación de datos por archivos CSV (RF06, Anexo 6.5)."""

import csv
import io
from collections.abc import Iterable
from typing import Any

import pyodbc
from pydantic import ValidationError

from aplicacion.esquemas.automatizacion import FilaComprobanteEntrada, FilaImportacionEntrada
from aplicacion.nucleo.errores import ErrorNegocio, desde_pyodbc
from aplicacion.nucleo.sesion import UsuarioActual
from aplicacion.repositorios import automatizacion as repositorio_automatizacion
from aplicacion.repositorios import clientes as repositorio_clientes
from aplicacion.repositorios import comprobantes as repositorio_comprobantes
from aplicacion.servicios.privacidad import datos_cliente_para

TAMANO_MAXIMO = 1024 * 1024  # 1 MB
FILAS_MAXIMAS = 5000
COLUMNAS = ("dni", "nombres", "apellidos", "telefono", "correo")
COLUMNAS_COMPROBANTES = ("dni", "tipo", "numero", "fecha_emision", "total")
_CAMPOS_CON_MENSAJE_PROPIO = {"dni", "telefono", "correo", "numero", "fecha_emision", "total"}


def _archivo_invalido(mensaje: str) -> ErrorNegocio:
    return ErrorNegocio(0, mensaje, 422)


# ---------------------------------------------------------------- importación
def leer_csv(
    nombre_archivo: str | None, contenido: bytes, obligatorias: tuple[str, ...] = COLUMNAS
) -> list[tuple[int, dict[str, str]]]:
    """Valida el archivo completo y devuelve sus filas de datos con el número de fila del archivo.

    Rechaza todo el archivo (sin guardar nada) si no es CSV, pesa más de 1 MB, tiene más de
    5,000 filas, no está en UTF-8 o le falta una columna obligatoria.
    """
    if not (nombre_archivo or "").lower().endswith(".csv"):
        raise _archivo_invalido("El archivo debe ser CSV (.csv)")
    if len(contenido) > TAMANO_MAXIMO:
        raise _archivo_invalido("El archivo supera el límite de 1 MB")
    try:
        texto = contenido.decode("utf-8-sig")
    except UnicodeDecodeError as exc:
        raise _archivo_invalido("El archivo debe estar guardado como «CSV UTF-8»") from exc

    lineas = texto.splitlines()
    encabezado = next((linea for linea in lineas if linea.strip()), "")
    if not encabezado:
        raise _archivo_invalido("El archivo está vacío")
    separador = ";" if encabezado.count(";") > encabezado.count(",") else ","

    lector = csv.reader(io.StringIO(texto), delimiter=separador)
    columnas: list[str] | None = None
    filas: list[tuple[int, dict[str, str]]] = []
    for valores in lector:
        if not any(v.strip() for v in valores):
            continue
        if columnas is None:
            columnas = [v.strip().lower() for v in valores]
            faltan = [c for c in obligatorias if c not in columnas]
            if len(faltan) == 1:
                raise _archivo_invalido(f"Falta la columna {faltan[0]}")
            if faltan:
                raise _archivo_invalido(f"Faltan las columnas {', '.join(faltan)}")
            continue
        fila = {
            c: (valores[i].strip() if i < len(valores) else "") for i, c in enumerate(columnas) if c in obligatorias
        }
        filas.append((lector.line_num, fila))
        if len(filas) > FILAS_MAXIMAS:
            raise _archivo_invalido("El archivo supera el máximo de 5,000 filas")
    return filas


def _motivo_validacion(error: ValidationError) -> str:
    """Primer error de la fila, en lenguaje del usuario (los validadores de DNI, teléfono y correo ya lo son)."""
    primero = error.errors()[0]
    campo = str(primero["loc"][0]) if primero.get("loc") else ""
    mensaje = str(primero.get("msg", "Dato no válido")).removeprefix("Value error, ")
    tipo = str(primero.get("type", ""))
    if mensaje == "Este campo es obligatorio" or tipo in ("missing", "string_too_short"):
        return f"Falta el dato {campo}"
    # Errores de formato que Pydantic describe en inglés
    if tipo == "literal_error":
        opciones = str(primero.get("ctx", {}).get("expected", "")).replace("'", "").replace(" or ", " o ")
        return f"El dato {campo} debe ser {opciones}"
    if tipo.startswith(("decimal_", "float_", "int_")):
        return f"El dato {campo} debe ser un número"
    if tipo.startswith(("date_", "datetime_")):
        return f"El dato {campo} debe ser una fecha AAAA-MM-DD o DD/MM/AAAA"
    if tipo == "string_too_long":
        return f"El dato {campo} es demasiado largo"
    if campo in _CAMPOS_CON_MENSAJE_PROPIO:
        return mensaje
    return f"{campo}: {mensaje}"


def importar(conn: pyodbc.Connection, nombre_archivo: str | None, contenido: bytes) -> dict[str, Any]:
    filas = leer_csv(nombre_archivo, contenido)
    creados = actualizados = 0
    errores: list[dict[str, Any]] = []
    dnis_vistos: set[str] = set()

    for numero, valores in filas:
        dni = valores.get("dni") or None
        try:
            datos = FilaImportacionEntrada.model_validate(valores)
        except ValidationError as exc:
            errores.append({"fila": numero, "dni": dni, "motivo": _motivo_validacion(exc)})
            continue
        if datos.dni.upper() in dnis_vistos:
            errores.append({"fila": numero, "dni": datos.dni, "motivo": "El DNI está repetido en el archivo"})
            continue
        dnis_vistos.add(datos.dni.upper())
        try:
            resultado = repositorio_clientes.importar_fila(
                conn,
                dni=datos.dni,
                nombres=datos.nombres,
                apellidos=datos.apellidos,
                telefono=datos.telefono,
                correo=datos.correo,
            )
        except pyodbc.Error as exc:
            negocio = desde_pyodbc(exc)
            if negocio is None:
                raise
            errores.append({"fila": numero, "dni": datos.dni, "motivo": negocio.mensaje})
            continue
        if resultado["resultado"] == "Creado":
            creados += 1
        else:
            actualizados += 1

    return {
        "filas_leidas": len(filas),
        "creados": creados,
        "actualizados": actualizados,
        "rechazados": len(errores),
        "errores": errores,
    }


def importar_comprobantes(conn: pyodbc.Connection, nombre_archivo: str | None, contenido: bytes) -> dict[str, Any]:
    """Registra cada fila como comprobante del cliente de ese DNI y abona sus puntos (`automatizacion-archivos`).

    Cada fila se registra por separado: una fila rechazada no afecta a las demás.
    """
    filas = leer_csv(nombre_archivo, contenido, COLUMNAS_COMPROBANTES)
    registrados = puntos = 0
    errores: list[dict[str, Any]] = []
    for numero, valores in filas:
        dni = valores.get("dni") or None
        try:
            datos = FilaComprobanteEntrada.model_validate(valores)
        except ValidationError as exc:
            errores.append({"fila": numero, "dni": dni, "motivo": _motivo_validacion(exc)})
            continue
        try:
            resultado = repositorio_comprobantes.registrar_por_dni(conn, datos)
        except pyodbc.Error as exc:
            negocio = desde_pyodbc(exc)
            if negocio is None:
                raise
            errores.append({"fila": numero, "dni": datos.dni, "motivo": negocio.mensaje})
            continue
        registrados += 1
        puntos += int(resultado["puntos"])
    return {
        "filas_leidas": len(filas),
        "registrados": registrados,
        "puntos": puntos,
        "rechazados": len(errores),
        "errores": errores,
    }


# ---------------------------------------------------------------- exportación
_INICIO_FORMULA = ("=", "+", "-", "@", "\t", "\r")


def _celda(valor: Any) -> str:
    """Texto seguro para Excel: neutraliza fórmulas en datos que vienen de archivos externos."""
    if valor is None:
        return ""
    texto = valor.isoformat() if hasattr(valor, "isoformat") else str(valor)
    if isinstance(valor, str) and texto.startswith(_INICIO_FORMULA):
        return "'" + texto
    return texto


def csv_seguro(columnas: tuple[str, ...], filas: Iterable[dict[str, Any]]) -> bytes:
    """CSV UTF-8 con BOM para Excel, con las celdas que parecen fórmulas neutralizadas."""
    salida = io.StringIO()
    escritor = csv.writer(salida, lineterminator="\r\n")
    escritor.writerow(columnas)
    for fila in filas:
        escritor.writerow([_celda(fila.get(c)) for c in columnas])
    # BOM para que Excel reconozca UTF-8 (tildes y eñes)
    return ("﻿" + salida.getvalue()).encode("utf-8")


COLUMNAS_CLIENTES = ("dni", "nombres", "apellidos", "telefono", "correo", "segmento", "fecha_registro", "saldo_puntos")
COLUMNAS_PROMOCIONES = (
    "codigo",
    "nombre",
    "estado",
    "descuento",
    "puntos_requeridos",
    "cupos",
    "cupos_disponibles",
    "fecha_inicio",
    "fecha_fin",
    "segmentos",
)


def exportar_clientes(conn: pyodbc.Connection, usuario: UsuarioActual) -> bytes:
    """DNI y teléfono enmascarados salvo para el Administrador (Anexo 6.6)."""
    filas = (datos_cliente_para(usuario, f) for f in repositorio_automatizacion.exportar_clientes(conn))
    return csv_seguro(COLUMNAS_CLIENTES, filas)


def exportar_promociones(conn: pyodbc.Connection) -> bytes:
    return csv_seguro(COLUMNAS_PROMOCIONES, repositorio_automatizacion.exportar_promociones(conn))
