import { HttpClient, HttpParams, HttpResponse } from '@angular/common/http';
import { Observable, tap } from 'rxjs';

function nombreDeArchivo(respuesta: HttpResponse<Blob>, porDefecto: string): string {
  const disposicion = respuesta.headers.get('Content-Disposition') ?? '';
  return /filename="([^"]+)"/.exec(disposicion)?.[1] ?? porDefecto;
}

/** Descarga un archivo con el nombre que da el servidor (la petición lleva el token de la sesión). */
export function descargarArchivo(
  http: HttpClient,
  url: string,
  porDefecto: string,
  params?: HttpParams,
): Observable<HttpResponse<Blob>> {
  return http.get(url, { responseType: 'blob', observe: 'response', params }).pipe(
    tap((respuesta) => {
      if (!respuesta.body) return;
      const enlace = document.createElement('a');
      const objeto = URL.createObjectURL(respuesta.body);
      enlace.href = objeto;
      enlace.download = nombreDeArchivo(respuesta, porDefecto);
      document.body.appendChild(enlace);
      enlace.click();
      enlace.remove();
      // Se libera después: si se revoca en el mismo instante, el navegador guarda un archivo vacío
      setTimeout(() => URL.revokeObjectURL(objeto), 30_000);
    }),
  );
}
