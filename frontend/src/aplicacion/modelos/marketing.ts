import { AplicaA } from './portal';
// Coinciden con backend/aplicacion/esquemas/marketing.py y promociones.py

export interface SegmentoResumen {
  id_segmento: number;
  segmento: string;
  clientes: number;
}

export interface Ejecucion {
  id_ejecucion: number | null;
  fecha: string | null;
  origen: 'Automatico' | 'Manual' | null;
  clientes_evaluados: number | null;
  cambios: number | null;
}

export interface Segmentos {
  segmentos: SegmentoResumen[];
  ultima_ejecucion: Ejecucion | null;
}

export interface ResumenMarketing extends Segmentos {
  clientes: number;
  por_aprobar: number;
  activas: number;
  canjes_mes: number;
}

export interface ClienteSegmento {
  id_cliente: number;
  nombres: string;
  apellidos: string;
  id_segmento: number;
  segmento: string;
  segmento_desde: string;
  visitas_90: number;
  id_juego_afinidad: number | null;
  afinidad: string | null;
  /** Solo para el Administrador. */
  gasto_90?: string;
}

export interface Recalculo {
  id_ejecucion: number;
  clientes_evaluados: number;
  cambios: number;
}

export type EstadoPromocion = 'Borrador' | 'Aprobada' | 'Activa' | 'Finalizada' | 'Agotada' | 'Suspendida';
export const ESTADOS_PROMOCION: EstadoPromocion[] = ['Borrador', 'Aprobada', 'Activa', 'Finalizada', 'Agotada', 'Suspendida'];

export interface PromocionGestion {
  id_promocion: number;
  codigo: string;
  nombre: string;
  descuento: string;
  puntos_requeridos: number;
  cupos: number;
  cupos_disponibles: number;
  canjes: number;
  fecha_inicio: string;
  fecha_fin: string;
  estado: EstadoPromocion;
  autor: string | null;
  segmentos: string | null;
  observacion_revision: string | null;
  fecha_aprobacion: string | null;
  aplica_a: AplicaA;
  tope_descuento: string | null;
  id_juego: number | null;
  juego: string | null;
  motivo_suspension: string | null;
  fecha_suspension: string | null;
}

export interface PromocionDetalle extends PromocionGestion {
  descripcion: string;
  ids_segmentos: number[];
}

export interface PromocionIn {
  codigo: string;
  nombre: string;
  descripcion: string;
  descuento: number;
  puntos_requeridos: number;
  cupos: number;
  fecha_inicio: string;
  fecha_fin: string;
  segmentos: number[];
  aplica_a: AplicaA;
  tope_descuento: number | null;
  id_juego: number | null;
}

export interface Aprobacion {
  id_promocion: number;
  estado: EstadoPromocion;
  avisos: number;
}
