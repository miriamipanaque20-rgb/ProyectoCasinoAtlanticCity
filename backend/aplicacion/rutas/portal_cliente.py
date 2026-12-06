"""Portal del cliente: solo sus propios datos (rol Cliente)."""

from datetime import date

import pyodbc
from fastapi import APIRouter, Depends, File, Form, Query, UploadFile, status

from aplicacion.esquemas.casos import (
    CasoDetalleSalida,
    CasoRegistradoSalida,
    CasoResumenSalida,
    ComentarioEntrada,
    ReaperturaEntrada,
    TipoCaso,
)
from aplicacion.esquemas.clientes import ClientePerfilSalida, DatosContactoClienteEntrada
from aplicacion.esquemas.comun import Pagina
from aplicacion.esquemas.portal_cliente import (
    CanjeSalida,
    CodigoCanjeSalida,
    InicioSalida,
    MarcadasSalida,
    MarcarLeidasEntrada,
    MovimientoSalida,
    NoLeidasSalida,
    NotificacionSalida,
    PromocionSalida,
    TipoMovimiento,
)
from aplicacion.nucleo.base_datos import obtener_conexion
from aplicacion.rutas.dependencias import UsuarioActual, requiere_cliente
from aplicacion.servicios import auditoria
from aplicacion.servicios import casos as servicio_casos
from aplicacion.servicios import portal_cliente as servicio

router = APIRouter(prefix="/mi", tags=["portal del cliente"])


@router.get("/inicio", response_model=InicioSalida)
def inicio(usuario: UsuarioActual = Depends(requiere_cliente), conn: pyodbc.Connection = Depends(obtener_conexion)):
    return servicio.inicio(conn, usuario.id_cliente)


@router.get("/puntos/movimientos", response_model=Pagina[MovimientoSalida])
def movimientos(
    desde: date | None = None,
    hasta: date | None = None,
    tipo: TipoMovimiento | None = None,
    concepto: str | None = Query(None, max_length=150),
    pagina: int = Query(1, ge=1),
    tamano: int = Query(20, ge=1, le=100),
    usuario: UsuarioActual = Depends(requiere_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    return servicio.movimientos(
        conn,
        usuario.id_cliente,
        desde=desde,
        hasta=hasta,
        tipo=tipo,
        concepto=concepto,
        pagina=pagina,
        tamano=tamano,
    )


@router.get("/promociones", response_model=list[PromocionSalida])
def promociones(
    usuario: UsuarioActual = Depends(requiere_cliente), conn: pyodbc.Connection = Depends(obtener_conexion)
):
    return servicio.promociones(conn, usuario.id_cliente)


@router.post("/casos", response_model=CasoRegistradoSalida, status_code=status.HTTP_201_CREATED)
async def registrar_caso(
    tipo: TipoCaso = Form(),
    id_categoria: int = Form(),
    asunto: str = Form(min_length=1, max_length=150),
    descripcion: str = Form(min_length=1, max_length=500),
    archivos: list[UploadFile] | None = File(None),
    usuario: UsuarioActual = Depends(requiere_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """Registra una queja, solicitud o problema con hasta 3 adjuntos (PDF, JPG o PNG de hasta 5 MB)."""
    return await servicio_casos.registrar(
        conn,
        id_cliente=usuario.id_cliente,
        tipo=tipo,
        id_categoria=id_categoria,
        asunto=asunto,
        descripcion=descripcion,
        adjuntos=archivos or [],
    )


@router.get("/casos", response_model=Pagina[CasoResumenSalida])
def mis_casos(
    pagina: int = Query(1, ge=1),
    tamano: int = Query(20, ge=1, le=100),
    usuario: UsuarioActual = Depends(requiere_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    return servicio_casos.mis_casos(conn, usuario.id_cliente, pagina, tamano)


@router.get("/casos/{id_incidencia}", response_model=CasoDetalleSalida)
def mi_caso(
    id_incidencia: int,
    usuario: UsuarioActual = Depends(requiere_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    return servicio_casos.mi_caso(conn, usuario.id_cliente, id_incidencia)


@router.post("/casos/{id_incidencia}/comentarios", response_model=CasoDetalleSalida)
def comentar_mi_caso(
    id_incidencia: int,
    datos: ComentarioEntrada,
    usuario: UsuarioActual = Depends(requiere_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """El cliente agrega información a su caso abierto."""
    return servicio_casos.comentar_como_cliente(conn, usuario.id_cliente, id_incidencia, datos.comentario)


@router.post("/casos/{id_incidencia}/reabrir", response_model=CasoDetalleSalida)
def reabrir_mi_caso(
    id_incidencia: int,
    datos: ReaperturaEntrada,
    usuario: UsuarioActual = Depends(requiere_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """Reabre un caso resuelto hasta 15 días después del cierre; vuelve a Pendiente."""
    return servicio_casos.reabrir(conn, usuario.id_cliente, id_incidencia, datos.motivo)


@router.post("/promociones/{id_promocion}/canje", response_model=CanjeSalida)
def canjear(
    id_promocion: int,
    usuario: UsuarioActual = Depends(requiere_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """Usa una promoción: descuenta los puntos y un cupo en una sola operación y devuelve el código de canje."""
    return servicio.canjear(conn, usuario.id_cliente, id_promocion)


@router.get("/canjes", response_model=list[CodigoCanjeSalida])
def mis_codigos(
    usuario: UsuarioActual = Depends(requiere_cliente), conn: pyodbc.Connection = Depends(obtener_conexion)
):
    """Mis códigos: los códigos de canje del cliente con su estado (Disponible, Usado o Vencido)."""
    return servicio.mis_canjes(conn, usuario.id_cliente)


@router.get("/notificaciones", response_model=Pagina[NotificacionSalida])
def avisos(
    pagina: int = Query(1, ge=1),
    tamano: int = Query(20, ge=1, le=100),
    usuario: UsuarioActual = Depends(requiere_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    return servicio.avisos(conn, usuario.id_usuario, pagina, tamano)


@router.get("/notificaciones/no-leidas", response_model=NoLeidasSalida)
def avisos_no_leidos(
    usuario: UsuarioActual = Depends(requiere_cliente), conn: pyodbc.Connection = Depends(obtener_conexion)
):
    return servicio.avisos_no_leidos(conn, usuario.id_usuario)


@router.post("/notificaciones/leer", response_model=MarcadasSalida)
def marcar_avisos_leidos(
    datos: MarcarLeidasEntrada,
    usuario: UsuarioActual = Depends(requiere_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """Marca como leídos los avisos indicados (o todos). Solo afecta los avisos propios."""
    return servicio.marcar_avisos_leidos(conn, usuario.id_usuario, datos.ids)


@router.put("/datos", response_model=ClientePerfilSalida)
def actualizar_mis_datos(
    datos: DatosContactoClienteEntrada,
    usuario: UsuarioActual = Depends(requiere_cliente),
    conn: pyodbc.Connection = Depends(obtener_conexion),
):
    """Mis datos: el cliente cambia su teléfono y su correo."""
    perfil = servicio.actualizar_datos(conn, usuario.id_cliente, datos.telefono, datos.correo)
    auditoria.registrar(
        conn,
        usuario,
        auditoria.ACTUALIZACION_CLIENTE,
        "Cliente",
        usuario.id_cliente,
        "El cliente actualizó su teléfono o correo",
    )
    return perfil


@router.post("/consentimiento", status_code=status.HTTP_204_NO_CONTENT)
def aceptar_consentimiento(
    usuario: UsuarioActual = Depends(requiere_cliente), conn: pyodbc.Connection = Depends(obtener_conexion)
) -> None:
    """El cliente acepta el tratamiento de sus datos personales."""
    servicio.aceptar_consentimiento(conn, usuario.id_cliente)
    auditoria.registrar(
        conn,
        usuario,
        auditoria.CONSENTIMIENTO,
        "Cliente",
        usuario.id_cliente,
        "Aceptó el tratamiento de sus datos personales",
    )
