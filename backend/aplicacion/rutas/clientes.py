"""Gestión de clientes para Servicio al Cliente y el Administrador."""

import pyodbc
from fastapi import APIRouter, Depends, Query, status

from aplicacion.esquemas.casos import CasoResumenSalida
from aplicacion.esquemas.clientes import (
    ActivacionEntrada,
    ClienteContactoEntrada,
    ClienteCrearEntrada,
    ClientePerfilSalida,
    ClienteResumenSalida,
    VisitaEntrada,
    VisitaRegistradaSalida,
    VisitaSalida,
)
from aplicacion.esquemas.comprobantes import (
    AjustePuntosEntrada,
    AjustePuntosSalida,
    AnulacionEntrada,
    AnulacionSalida,
    ComprobanteEntrada,
    ComprobanteRegistradoSalida,
    ComprobanteSalida,
)
from aplicacion.esquemas.comun import Pagina
from aplicacion.esquemas.cuentas import ContrasenaTemporalEntrada
from aplicacion.nucleo.base_datos import obtener_conexion
from aplicacion.rutas.dependencias import UsuarioActual, requiere_admin, requiere_servicio_cliente
from aplicacion.servicios import auditoria
from aplicacion.servicios import casos as servicio_casos
from aplicacion.servicios import clientes as servicio
from aplicacion.servicios import comprobantes as servicio_comprobantes
from aplicacion.servicios import cuentas as servicio_cuentas

router = APIRouter(prefix="/clientes", tags=["clientes"])


@router.get("", response_model=Pagina[ClienteResumenSalida])
def buscar(
    texto: str | None = Query(None, max_length=100),
    pagina: int = Query(1, ge=1),
    tamano: int = Query(20, ge=1, le=100),
    usuario: UsuarioActual = Depends(requiere_servicio_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    return servicio.buscar(conn, usuario, texto, pagina, tamano)


@router.post("", response_model=ClientePerfilSalida, status_code=status.HTTP_201_CREATED)
def registrar(
    datos: ClienteCrearEntrada,
    usuario: UsuarioActual = Depends(requiere_servicio_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    perfil = servicio.registrar(conn, usuario, datos)
    auditoria.registrar(
        conn,
        usuario,
        auditoria.REGISTRO_CLIENTE,
        "Cliente",
        perfil["id_cliente"],
        f"{datos.nombres} {datos.apellidos}; consentimiento registrado",
    )
    return perfil


@router.get("/{id_cliente}", response_model=ClientePerfilSalida)
def obtener(
    id_cliente: int,
    usuario: UsuarioActual = Depends(requiere_servicio_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    perfil = servicio.obtener_perfil(conn, usuario, id_cliente)
    if usuario.es_admin:
        # El Administrador ve DNI y teléfono completos: queda en la bitácora
        auditoria.registrar(
            conn,
            usuario,
            auditoria.CONSULTA_DATOS_SENSIBLES,
            "Cliente",
            id_cliente,
            f"Perfil completo de {perfil['nombres']} {perfil['apellidos']}",
        )
    return perfil


@router.put("/{id_cliente}", response_model=ClientePerfilSalida)
def actualizar(
    id_cliente: int,
    datos: ClienteContactoEntrada,
    usuario: UsuarioActual = Depends(requiere_servicio_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    perfil = servicio.actualizar(conn, usuario, id_cliente, datos)
    auditoria.registrar(conn, usuario, auditoria.ACTUALIZACION_CLIENTE, "Cliente", id_cliente, "Datos de contacto")
    return perfil


@router.post("/{id_cliente}/visitas", response_model=VisitaRegistradaSalida, status_code=status.HTTP_201_CREATED)
def registrar_visita(
    id_cliente: int,
    datos: VisitaEntrada,
    usuario: UsuarioActual = Depends(requiere_servicio_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    return servicio.registrar_visita(conn, usuario, id_cliente, datos.id_juego)


@router.get("/{id_cliente}/casos", response_model=Pagina[CasoResumenSalida])
def listar_casos(
    id_cliente: int,
    pagina: int = Query(1, ge=1),
    tamano: int = Query(20, ge=1, le=100),
    _: UsuarioActual = Depends(requiere_servicio_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    return servicio_casos.casos_de_cliente(conn, id_cliente, pagina, tamano)


@router.get("/{id_cliente}/visitas", response_model=Pagina[VisitaSalida])
def listar_visitas(
    id_cliente: int,
    pagina: int = Query(1, ge=1),
    tamano: int = Query(20, ge=1, le=100),
    _: UsuarioActual = Depends(requiere_servicio_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    return servicio.listar_visitas(conn, id_cliente, pagina, tamano)


@router.post(
    "/{id_cliente}/comprobantes", response_model=ComprobanteRegistradoSalida, status_code=status.HTTP_201_CREATED
)
def registrar_comprobante(
    id_cliente: int,
    datos: ComprobanteEntrada,
    usuario: UsuarioActual = Depends(requiere_servicio_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """Registra un comprobante de consumo y abona sus puntos (Anexo 6.2)."""
    resultado = servicio_comprobantes.registrar(conn, id_cliente, datos)
    auditoria.registrar(
        conn,
        usuario,
        auditoria.REGISTRO_COMPROBANTE,
        "Cliente",
        id_cliente,
        f"{datos.tipo} {datos.numero} por S/ {datos.total}: +{resultado['puntos']} puntos",
    )
    return resultado


@router.get("/{id_cliente}/comprobantes", response_model=list[ComprobanteSalida])
def listar_comprobantes(
    id_cliente: int,
    _: UsuarioActual = Depends(requiere_servicio_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    return servicio_comprobantes.listar(conn, id_cliente)


@router.post("/{id_cliente}/comprobantes/{id_comprobante}/anular", response_model=AnulacionSalida)
def anular_comprobante(
    id_cliente: int,
    id_comprobante: int,
    datos: AnulacionEntrada,
    usuario: UsuarioActual = Depends(requiere_servicio_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """Anula un comprobante con motivo y descuenta los puntos que abonó."""
    resultado = servicio_comprobantes.anular(conn, usuario, id_cliente, id_comprobante, datos.motivo)
    auditoria.registrar(
        conn,
        usuario,
        auditoria.ANULACION_COMPROBANTE,
        "Cliente",
        id_cliente,
        f"{resultado['numero']}: -{resultado['puntos_descontados']} puntos. Motivo: {datos.motivo}"[:400],
    )
    return resultado


@router.post("/{id_cliente}/puntos/ajustes", response_model=AjustePuntosSalida)
def ajustar_puntos(
    id_cliente: int,
    datos: AjustePuntosEntrada,
    usuario: UsuarioActual = Depends(requiere_admin),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """Solo el Administrador: suma o resta puntos con motivo, sin dejar el saldo negativo."""
    resultado = servicio_comprobantes.ajustar_puntos(conn, id_cliente, datos.puntos, datos.motivo)
    auditoria.registrar(
        conn,
        usuario,
        auditoria.AJUSTE_PUNTOS,
        "Cliente",
        id_cliente,
        f"{datos.puntos:+d} puntos. Motivo: {datos.motivo}"[:400],
    )
    return resultado


@router.post("/{id_cliente}/activar", response_model=ClientePerfilSalida)
def activar(
    id_cliente: int,
    datos: ActivacionEntrada,
    usuario: UsuarioActual = Depends(requiere_servicio_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """Asigna contraseña a un cliente sin acceso (importado por CSV) y lo deja Activo."""
    perfil = servicio_comprobantes.activar(conn, usuario, id_cliente, datos)
    auditoria.registrar(conn, usuario, auditoria.ACTIVACION_CLIENTE, "Cliente", id_cliente, "Acceso al portal activado")
    return perfil


@router.post("/{id_cliente}/restablecer-contrasena", status_code=status.HTTP_204_NO_CONTENT)
def restablecer_contrasena(
    id_cliente: int,
    datos: ContrasenaTemporalEntrada,
    usuario: UsuarioActual = Depends(requiere_servicio_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
) -> None:
    """Contraseña temporal para un cliente que olvidó la suya; debe cambiarla al ingresar."""
    servicio_cuentas.restablecer_cliente(conn, usuario, id_cliente, datos.password)
