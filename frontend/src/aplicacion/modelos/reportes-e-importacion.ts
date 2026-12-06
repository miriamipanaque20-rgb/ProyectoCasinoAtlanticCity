// Coinciden con backend/aplicacion/esquemas/reportes.py y automatizacion.py

export interface ClienteActivo {
  posicion: number;
  id_cliente: number;
  nombres: string;
  apellidos: string;
  id_segmento: number | null;
  segmento: string | null;
  visitas: number;
  puntos: number;
  id_juego: number | null;
  juego: string | null;
  /** Solo llega cuando consulta el Administrador. */
  gasto?: string;
}

export interface FiltrosReporte {
  desde: string;
  hasta: string;
  id_segmento: number | null;
  id_juego: number | null;
}

export interface PromocionReporte {
  id_promocion: number;
  codigo: string;
  nombre: string;
  estado: string;
  fecha_inicio: string;
  fecha_fin: string;
  puntos_requeridos: number;
  cupos: number;
  segmentos: string | null;
  canjes_periodo: number;
  puntos_canjeados: number;
  cupos_usados: number;
  porcentaje_uso: string;
}

export interface FiltrosReportePromociones {
  desde: string;
  hasta: string;
  estado: string | null;
  id_segmento: number | null;
}

export interface FilaRechazada {
  fila: number;
  dni: string | null;
  motivo: string;
}

export interface ResumenComprobantes {
  filas_leidas: number;
  registrados: number;
  /** Puntos abonados en total. */
  puntos: number;
  rechazados: number;
  errores: FilaRechazada[];
}

export interface ResumenImportacion {
  filas_leidas: number;
  creados: number;
  actualizados: number;
  rechazados: number;
  errores: FilaRechazada[];
}
