/** Reglas del periodo de los reportes (requisito `reportes`): por defecto 90 días hasta hoy, máximo 366. */
export const DIAS_POR_DEFECTO = 90;
export const DIAS_MAXIMOS = 366;

/** Segmentos del modelo original (tabla SEGMENTOS); los filtros envían su id. */
export const SEGMENTOS = [
  { id: 4, nombre: 'VIP' },
  { id: 3, nombre: 'Oro' },
  { id: 2, nombre: 'Plata' },
  { id: 1, nombre: 'Bronce' },
];

export function iso(d: Date): string {
  return new Date(d.getTime() - d.getTimezoneOffset() * 60000).toISOString().slice(0, 10);
}

export function periodoPorDefecto(): { desde: string; hasta: string } {
  return { desde: iso(new Date(Date.now() - DIAS_POR_DEFECTO * 86_400_000)), hasta: iso(new Date()) };
}

/** Devuelve el mensaje de error del periodo, o null si es válido. */
export function errorDePeriodo(desde: string, hasta: string): string | null {
  if (!desde || !hasta) return 'Elige la fecha inicial y la final.';
  if (desde > hasta) return 'La fecha inicial no puede ser posterior a la final.';
  const dias = Math.round((Date.parse(hasta) - Date.parse(desde)) / 86_400_000) + 1;
  if (dias > DIAS_MAXIMOS) return 'El periodo no puede superar 366 días.';
  return null;
}

export function textoFecha(s: string): string {
  return new Date(`${s}T00:00:00`).toLocaleDateString('es-PE', { day: 'numeric', month: 'short', year: 'numeric' });
}
