import { HttpClient, HttpParams } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';
import {
  Aprobacion,
  ClienteSegmento,
  EstadoPromocion,
  PromocionDetalle,
  PromocionGestion,
  PromocionIn,
  Recalculo,
  ResumenMarketing,
  Segmentos,
} from '../../modelos/marketing';
import { Pagina } from '../../modelos/portal';

const API = '/api/v1';

@Injectable({ providedIn: 'root' })
export class MarketingServicio {
  private readonly http = inject(HttpClient);

  resumen(): Observable<ResumenMarketing> {
    return this.http.get<ResumenMarketing>(`${API}/marketing/resumen`);
  }

  segmentos(): Observable<Segmentos> {
    return this.http.get<Segmentos>(`${API}/marketing/segmentos`);
  }

  clientes(idSegmento: number | null, idJuego: number | null, pagina: number, tamano = 20) {
    let params = new HttpParams().set('pagina', pagina).set('tamano', tamano);
    if (idSegmento) params = params.set('id_segmento', idSegmento);
    if (idJuego) params = params.set('id_juego', idJuego);
    return this.http.get<Pagina<ClienteSegmento>>(`${API}/marketing/segmentos/clientes`, { params });
  }

  recalcular(): Observable<Recalculo> {
    return this.http.post<Recalculo>(`${API}/marketing/segmentos/recalcular`, {});
  }

  promociones(estado: EstadoPromocion | null, pagina: number, tamano = 20): Observable<Pagina<PromocionGestion>> {
    let params = new HttpParams().set('pagina', pagina).set('tamano', tamano);
    if (estado) params = params.set('estado', estado);
    return this.http.get<Pagina<PromocionGestion>>(`${API}/promociones`, { params });
  }

  promocion(id: number): Observable<PromocionDetalle> {
    return this.http.get<PromocionDetalle>(`${API}/promociones/${id}`);
  }

  crear(datos: PromocionIn): Observable<PromocionDetalle> {
    return this.http.post<PromocionDetalle>(`${API}/promociones`, datos);
  }

  actualizar(id: number, datos: PromocionIn): Observable<PromocionDetalle> {
    return this.http.put<PromocionDetalle>(`${API}/promociones/${id}`, datos);
  }

  aprobar(id: number): Observable<Aprobacion> {
    return this.http.post<Aprobacion>(`${API}/promociones/${id}/aprobar`, {});
  }

  devolver(id: number, observacion: string): Observable<PromocionDetalle> {
    return this.http.post<PromocionDetalle>(`${API}/promociones/${id}/devolver`, { observacion });
  }

  /** Marketing o el Administrador: deja de mostrarse y de canjearse; los códigos emitidos siguen sirviendo. */
  suspender(id: number, motivo: string): Observable<Aprobacion> {
    return this.http.post<Aprobacion>(`${API}/promociones/${id}/suspender`, { motivo });
  }

  /** Solo el Administrador. */
  reactivar(id: number): Observable<Aprobacion> {
    return this.http.post<Aprobacion>(`${API}/promociones/${id}/reactivar`, {});
  }
}
