"""API para sistemas externos (caja): códigos de canje y comprobantes.

Se autentica con la cabecera X-API-Key (variable CLAVE_API_EXTERNA del backend), no con sesión de usuario.
"""

import pyodbc
from fastapi import APIRouter, Depends, status

from aplicacion.esquemas.automatizacion import FilaComprobanteEntrada
from aplicacion.esquemas.comprobantes import ComprobanteRegistradoSalida
from aplicacion.esquemas.sistemas_externos import CodigoExternoSalida, UsoCodigoEntrada
from aplicacion.nucleo.base_datos import obtener_conexion
from aplicacion.repositorios import comprobantes as repositorio_comprobantes
from aplicacion.rutas.dependencias import requiere_sistema_externo
from aplicacion.servicios import auditoria
from aplicacion.servicios import sistemas_externos as servicio

router = APIRouter(prefix="/externo", tags=["integración externa"], dependencies=[Depends(requiere_sistema_externo)])


@router.get("/codigos/{codigo}", response_model=CodigoExternoSalida)
def consultar_codigo(codigo: str, conn: pyodbc.Connection = Depends(obtener_conexion)):
    """Estado, % de descuento, promoción y cliente (DNI enmascarado) de un código de canje."""
    return servicio.consultar(conn, codigo)


@router.post("/codigos/{codigo}/uso", response_model=CodigoExternoSalida)
def usar_codigo(codigo: str, datos: UsoCodigoEntrada, conn: pyodbc.Connection = Depends(obtener_conexion)):
    """Marca el código como usado (una sola vez) con la referencia del pago."""
    resultado = servicio.usar(conn, codigo, datos.referencia)
    auditoria.registrar(
        conn,
        None,
        auditoria.USO_CODIGO_CANJE,
        "Canje",
        resultado["codigo"],
        f"{resultado['promocion']} ({resultado['descuento']:g} %); referencia {datos.referencia}",
        actor="Sistema externo (caja)",
    )
    return resultado


@router.post("/comprobantes", response_model=ComprobanteRegistradoSalida, status_code=status.HTTP_201_CREATED)
def registrar_comprobante(datos: FilaComprobanteEntrada, conn: pyodbc.Connection = Depends(obtener_conexion)):
    """La caja registra un comprobante por el DNI del cliente; abona sus puntos como el registro manual."""
    resultado = repositorio_comprobantes.registrar_por_dni(conn, datos)
    auditoria.registrar(
        conn,
        None,
        auditoria.REGISTRO_COMPROBANTE,
        "Comprobante",
        f"{datos.tipo} {datos.numero}",
        f"S/ {datos.total}: +{resultado['puntos']} puntos",
        actor="Sistema externo (caja)",
    )
    return resultado
