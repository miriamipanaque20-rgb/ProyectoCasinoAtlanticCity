import { HttpClient, HttpParams, HttpResponse } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';
import { descargarArchivo } from '../../servicios/descargas';
import {
  ClienteActivo,
  FiltrosReporte,
  FiltrosReportePromociones,
  PromocionReporte,
} from '../../modelos/reportes-e-importacion';
import { Pagina } from '../../modelos/portal';

function paramsClientes(filtros: FiltrosReporte): HttpParams {
  let params = new HttpParams().set('desde', filtros.desde).set('hasta', filtros.hasta);
  if (filtros.id_segmento !== null) params = params.set('id_segmento', filtros.id_segmento);
  if (filtros.id_juego !== null) params = params.set('id_juego', filtros.id_juego);
  return params;
}

function paramsPromociones(filtros: FiltrosReportePromociones): HttpParams {
  let params = new HttpParams().set('desde', filtros.desde).set('hasta', filtros.hasta);
  if (filtros.estado) params = params.set('estado', filtros.estado);
  if (filtros.id_segmento !== null) params = params.set('id_segmento', filtros.id_segmento);
  return params;
}

@Injectable({ providedIn: 'root' })
export class ReportesServicio {
  private readonly http = inject(HttpClient);

  clientesActivos(filtros: FiltrosReporte, pagina: number, tamano = 20): Observable<Pagina<ClienteActivo>> {
    const params = paramsClientes(filtros).set('pagina', pagina).set('tamano', tamano);
    return this.http.get<Pagina<ClienteActivo>>('/api/v1/reportes/clientes-activos', { params });
  }

  promociones(filtros: FiltrosReportePromociones, pagina: number, tamano = 20): Observable<Pagina<PromocionReporte>> {
    const params = paramsPromociones(filtros).set('pagina', pagina).set('tamano', tamano);
    return this.http.get<Pagina<PromocionReporte>>('/api/v1/reportes/promociones', { params });
  }

  /** CSV con los filtros aplicados y todas las filas (requisito `reportes`). */
  descargarClientesActivos(filtros: FiltrosReporte): Observable<HttpResponse<Blob>> {
    return descargarArchivo(this.http, '/api/v1/reportes/clientes-activos/csv', 'clientes_activos.csv', paramsClientes(filtros));
  }

  descargarPromociones(filtros: FiltrosReportePromociones): Observable<HttpResponse<Blob>> {
    return descargarArchivo(this.http, '/api/v1/reportes/promociones/csv', 'promociones.csv', paramsPromociones(filtros));
  }
}
