import { HttpClient, HttpResponse } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';
import { descargarArchivo } from '../../servicios/descargas';
import { ResumenComprobantes, ResumenImportacion } from '../../modelos/reportes-e-importacion';

export type Exportacion = 'clientes' | 'promociones';

/** Límites del Anexo 6.5 (el backend vuelve a validarlos). */
export const MAX_BYTES_CSV = 1024 * 1024;

const API = '/api/v1/automatizacion';

@Injectable({ providedIn: 'root' })
export class AutomatizacionServicio {
  private readonly http = inject(HttpClient);

  importar(archivo: File): Observable<ResumenImportacion> {
    const datos = new FormData();
    datos.append('archivo', archivo);
    return this.http.post<ResumenImportacion>(`${API}/importaciones`, datos);
  }

  /** Comprobantes de consumo de la caja: cada fila abona sus puntos (requisito `automatizacion-archivos`). */
  importarComprobantes(archivo: File): Observable<ResumenComprobantes> {
    const datos = new FormData();
    datos.append('archivo', archivo);
    return this.http.post<ResumenComprobantes>(`${API}/importaciones/comprobantes`, datos);
  }

  exportar(tipo: Exportacion): Observable<HttpResponse<Blob>> {
    return descargarArchivo(this.http, `${API}/exportaciones/${tipo}`, `${tipo}.csv`);
  }
}
