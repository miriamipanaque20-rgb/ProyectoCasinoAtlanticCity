// Coinciden con backend/aplicacion/esquemas (clientes.py, portal_cliente.py, casos.py, comun.py)

export interface Pagina<T> {
  items: T[];
  total: number;
  pagina: number;
  tamano: number;
}

export interface ClientePerfil {
  id_cliente: number;
  /** Para que el Administrador bloquee o desbloquee el acceso. */
  id_usuario?: number;
  dni: string;
  nombres: string;
  apellidos: string;
  telefono: string;
  correo: string;
  fecha_registro: string;
  estado: string;
  segmento: string | null;
  saldo: number;
  id_referente: number | null;
  dni_referente: string | null;
  nombre_referente: string | null;
}

export type TipoMovimiento = 'Acumulacion' | 'Canje' | 'Ajuste';

/** Consumo al que se aplica el descuento de una promoción (requisito `gestion-promociones`). */
export type AplicaA = 'Todos' | 'Bar' | 'Restaurante' | 'Juego' | 'Entradas y eventos' | 'Estacionamiento';
export const OPCIONES_APLICA_A: AplicaA[] = ['Todos', 'Bar', 'Restaurante', 'Juego', 'Entradas y eventos', 'Estacionamiento'];

/** Texto del alcance para el cliente y la caja: «En Restaurante · hasta S/ 50.00». */
export function textoAlcance(aplicaA: AplicaA, tope: number | string | null): string {
  const donde = aplicaA === 'Todos' ? 'En todos los consumos' : aplicaA === 'Juego' ? 'En juego' : `En ${aplicaA}`;
  return tope == null ? donde : `${donde}, hasta S/ ${Number(tope).toFixed(2)} de descuento`;
}

export interface Movimiento {
  id_movimiento: number;
  fecha: string;
  concepto: string;
  tipo_movimiento: TipoMovimiento;
  puntos: number;
  saldo: number;
}

export interface Promocion {
  id_promocion: number;
  codigo: string;
  nombre: string;
  descripcion: string;
  descuento: number;
  puntos_requeridos: number;
  fecha_inicio: string;
  fecha_fin: string;
  cupos_disponibles: number;
  puntos_faltantes: number;
  ya_canjeada: boolean;
  aplica_a: AplicaA;
  tope_descuento: number | null;
  /** La promoción es solo para quienes juegan este juego. */
  juego: string | null;
}

export interface Canje {
  id_canje: number;
  saldo: number;
  cupos_disponibles: number;
  estado_promocion: 'Activa' | 'Agotada';
  /** Código único que el cliente presenta en la caja (requisito `codigos-canje`). */
  codigo: string;
  descuento: number;
  vence: string;
  aplica_a: AplicaA;
  tope_descuento: number | null;
}

export type EstadoCodigo = 'Disponible' | 'Usado' | 'Vencido';

/** Un código de "Mis códigos". Los canjes anteriores al código no lo tienen (null) y figuran como Usados. */
export interface CodigoCanje {
  id_canje: number;
  codigo: string | null;
  fecha_canje: string;
  fecha_uso: string | null;
  id_promocion: number;
  codigo_promocion: string;
  promocion: string;
  descuento: number;
  vence: string;
  estado_codigo: EstadoCodigo;
  aplica_a: AplicaA;
  tope_descuento: number | null;
}

export interface Aviso {
  id_notificacion: number;
  mensaje: string;
  fecha: string;
  estado: 'No leida' | 'Leida';
  id_promocion: number | null;
  /** Aviso de un caso: lleva a su detalle. */
  id_incidencia?: number | null;
}

export interface Inicio {
  perfil: ClientePerfil;
  ultimos_movimientos: Movimiento[];
  promociones: Promocion[];
}

export interface FiltrosMovimientos {
  desde?: string;
  hasta?: string;
  tipo?: TipoMovimiento | '';
  concepto?: string;
  pagina: number;
  tamano: number;
}

export type TipoCaso = 'Queja' | 'Solicitud' | 'Problema';
export type EstadoCaso = 'Pendiente' | 'En proceso' | 'Resuelta';

export interface CasoResumen {
  id_incidencia: number;
  numero_caso: string;
  tipo: TipoCaso;
  categoria: string;
  asunto: string;
  estado: EstadoCaso;
  fecha_registro: string;
  fecha_cierre: string | null;
  id_cliente?: number | null;
  cliente?: string | null;
  responsable?: string | null;
}

export interface HistorialCaso {
  id_historial: number;
  estado_anterior: EstadoCaso | null;
  estado_nuevo: EstadoCaso;
  comentario: string | null;
  fecha_cambio: string;
  empleado: string | null;
  /** Comentario sin cambio de estado (requisito `atencion-cliente`). */
  tipo: 'Estado' | 'Comentario';
  /** El autor es el cliente (comentario o reapertura). */
  es_cliente: boolean;
  cliente: string | null;
}

export interface Adjunto {
  id_adjunto: number;
  nombre_archivo: string;
  tipo_archivo: 'PDF' | 'JPG' | 'PNG';
  fecha_carga: string;
}

export interface CasoDetalle extends CasoResumen {
  id_categoria: number;
  descripcion: string;
  respuesta_solucion: string | null;
  id_cliente: number;
  cliente: string;
  dni_cliente: string;
  id_responsable: number | null;
  responsable: string | null;
  historial: HistorialCaso[];
  adjuntos: Adjunto[];
}

export interface CasoRegistrado {
  id_incidencia: number;
  numero_caso: string;
}

export interface Categoria {
  id_categoria: number;
  nombre: string;
}

export interface Juego {
  id_juego: number;
  nombre: string;
  descripcion: string | null;
}

export const TIPOS_CASO: TipoCaso[] = ['Queja', 'Solicitud', 'Problema'];
export const ETIQUETA_MOVIMIENTO: Record<TipoMovimiento, string> = {
  Acumulacion: 'Acumulación',
  Canje: 'Canje',
  Ajuste: 'Ajuste',
};
