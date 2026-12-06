from datetime import date, datetime
from typing import Literal

from pydantic import BaseModel

from aplicacion.esquemas.clientes import ClientePerfilSalida

TipoMovimiento = Literal["Acumulacion", "Canje", "Ajuste"]
AplicaA = Literal["Todos", "Bar", "Restaurante", "Juego", "Entradas y eventos", "Estacionamiento"]


class MovimientoSalida(BaseModel):
    id_movimiento: int
    fecha: datetime
    concepto: str
    tipo_movimiento: TipoMovimiento
    puntos: int
    saldo: int  # saldo acumulado después de este movimiento


class PromocionSalida(BaseModel):
    id_promocion: int
    codigo: str
    nombre: str
    descripcion: str
    descuento: float
    puntos_requeridos: int
    fecha_inicio: date
    fecha_fin: date
    cupos_disponibles: int
    puntos_faltantes: int  # 0 si el saldo del cliente alcanza
    ya_canjeada: bool = False
    aplica_a: AplicaA = "Todos"  # consumo al que se aplica el descuento
    tope_descuento: float | None = None  # descuento máximo en soles
    juego: str | None = None  # promoción dirigida a quienes juegan este juego


class CanjeSalida(BaseModel):
    id_canje: int
    saldo: int  # saldo del cliente después del canje
    cupos_disponibles: int
    estado_promocion: Literal["Activa", "Agotada"]
    codigo: str  # código único que el cliente presenta en la caja
    descuento: float
    vence: date
    aplica_a: AplicaA = "Todos"
    tope_descuento: float | None = None


EstadoCodigo = Literal["Disponible", "Usado", "Vencido"]


class CodigoCanjeSalida(BaseModel):
    """Un código de "Mis códigos". Los canjes anteriores al código no lo tienen y figuran como Usados."""

    id_canje: int
    codigo: str | None
    fecha_canje: datetime
    fecha_uso: datetime | None
    id_promocion: int
    codigo_promocion: str
    promocion: str
    descuento: float
    vence: date
    estado_codigo: EstadoCodigo
    aplica_a: AplicaA = "Todos"
    tope_descuento: float | None = None


class NotificacionSalida(BaseModel):
    id_notificacion: int
    mensaje: str
    fecha: datetime
    estado: Literal["No leida", "Leida"]
    id_promocion: int | None
    id_incidencia: int | None = None  # aviso de un caso: lleva a su detalle


class NoLeidasSalida(BaseModel):
    no_leidas: int


class MarcarLeidasEntrada(BaseModel):
    ids: list[int] | None = None  # None: todos


class MarcadasSalida(BaseModel):
    marcadas: int


class InicioSalida(BaseModel):
    perfil: ClientePerfilSalida
    ultimos_movimientos: list[MovimientoSalida]
    promociones: list[PromocionSalida]
