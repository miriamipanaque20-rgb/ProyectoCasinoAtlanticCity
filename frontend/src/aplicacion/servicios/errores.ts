import { HttpErrorResponse } from '@angular/common/http';
import { ErrorApi } from '../modelos/autenticacion';

/** Mensaje claro para mostrar a partir de un error HTTP del backend. */
export function mensajeDeError(error: unknown, porDefecto = 'No se pudo completar la operación. Intente de nuevo.'): string {
  if (error instanceof HttpErrorResponse) {
    if (error.status === 0) return 'No hay conexión con el servidor. Revise su conexión e intente de nuevo.';
    const cuerpo = error.error as Partial<ErrorApi> | null;
    if (cuerpo && typeof cuerpo.detail === 'string') return cuerpo.detail;
  }
  return porDefecto;
}

/** Errores por campo (validación del backend), indexados por nombre de campo. */
export function erroresPorCampo(error: unknown): Record<string, string> {
  if (!(error instanceof HttpErrorResponse)) return {};
  const lista = (error.error as Partial<ErrorApi> | null)?.errores ?? [];
  return Object.fromEntries(lista.map((e) => [e.campo, e.mensaje]));
}
