import { HttpClient } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable, tap } from 'rxjs';
import { Adjunto } from '../modelos/portal';

export const MAX_ADJUNTOS = 3;
export const MAX_BYTES_ADJUNTO = 5 * 1024 * 1024;
const EXTENSIONES = ['pdf', 'jpg', 'jpeg', 'png'];

/** Validación previa en el navegador (el backend vuelve a validar el contenido real). */
export function validarAdjuntos(archivos: File[]): string | null {
  if (archivos.length > MAX_ADJUNTOS) return 'Puedes adjuntar como máximo 3 archivos.';
  for (const a of archivos) {
    const extension = a.name.split('.').pop()?.toLowerCase() ?? '';
    if (!EXTENSIONES.includes(extension)) return `El archivo «${a.name}» no es PDF, JPG o PNG.`;
    if (a.size > MAX_BYTES_ADJUNTO) return `El archivo «${a.name}» supera el máximo de 5 MB.`;
    if (a.size === 0) return `El archivo «${a.name}» está vacío.`;
  }
  return null;
}

@Injectable({ providedIn: 'root' })
export class AdjuntosServicio {
  private readonly http = inject(HttpClient);

  /** Descarga el archivo con su nombre original (la petición lleva el token de la sesión). */
  descargar(adjunto: Adjunto): Observable<Blob> {
    return this.http.get(`/api/v1/adjuntos/${adjunto.id_adjunto}`, { responseType: 'blob' }).pipe(
      tap((blob) => {
        const url = URL.createObjectURL(blob);
        const enlace = document.createElement('a');
        enlace.href = url;
        enlace.download = adjunto.nombre_archivo;
        document.body.appendChild(enlace);
        enlace.click();
        enlace.remove();
        // Se libera después: si se revoca en el mismo instante, el navegador guarda un archivo vacío
        setTimeout(() => URL.revokeObjectURL(url), 30_000);
      }),
    );
  }
}
