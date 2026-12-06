import { HttpClient, HttpParams } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';
import {
  Aviso,
  Canje,
  ClientePerfil,
  CodigoCanje,
  CasoDetalle,
  CasoRegistrado,
  CasoResumen,
  FiltrosMovimientos,
  Inicio,
  Movimiento,
  Pagina,
  Promocion,
} from '../../modelos/portal';
import { NuevoCaso, formularioCaso } from '../../servicios/casos';

const API = '/api/v1/mi';

@Injectable({ providedIn: 'root' })
export class PortalClienteServicio {
  private readonly http = inject(HttpClient);

  inicio(): Observable<Inicio> {
    return this.http.get<Inicio>(`${API}/inicio`);
  }

  promociones(): Observable<Promocion[]> {
    return this.http.get<Promocion[]>(`${API}/promociones`);
  }

  movimientos(filtros: FiltrosMovimientos): Observable<Pagina<Movimiento>> {
    let params = new HttpParams().set('pagina', filtros.pagina).set('tamano', filtros.tamano);
    if (filtros.desde) params = params.set('desde', filtros.desde);
    if (filtros.hasta) params = params.set('hasta', filtros.hasta);
    if (filtros.tipo) params = params.set('tipo', filtros.tipo);
    if (filtros.concepto?.trim()) params = params.set('concepto', filtros.concepto.trim());
    return this.http.get<Pagina<Movimiento>>(`${API}/puntos/movimientos`, { params });
  }

  registrarCaso(caso: NuevoCaso): Observable<CasoRegistrado> {
    return this.http.post<CasoRegistrado>(`${API}/casos`, formularioCaso(caso));
  }

  misCasos(pagina = 1, tamano = 10): Observable<Pagina<CasoResumen>> {
    return this.http.get<Pagina<CasoResumen>>(`${API}/casos`, { params: { pagina, tamano } });
  }

  miCaso(id: number): Observable<CasoDetalle> {
    return this.http.get<CasoDetalle>(`${API}/casos/${id}`);
  }

  /** Agrega información a un caso abierto (requisito `atencion-cliente`). */
  comentarCaso(id: number, comentario: string): Observable<CasoDetalle> {
    return this.http.post<CasoDetalle>(`${API}/casos/${id}/comentarios`, { comentario });
  }

  /** Reabre un caso resuelto hasta 15 días después del cierre. */
  reabrirCaso(id: number, motivo: string): Observable<CasoDetalle> {
    return this.http.post<CasoDetalle>(`${API}/casos/${id}/reabrir`, { motivo });
  }

  canjear(idPromocion: number): Observable<Canje> {
    return this.http.post<Canje>(`${API}/promociones/${idPromocion}/canje`, {});
  }

  /** Mis datos: el cliente cambia su teléfono y su correo. */
  actualizarDatos(datos: { telefono: string; correo: string }): Observable<ClientePerfil> {
    return this.http.put<ClientePerfil>(`${API}/datos`, datos);
  }

  /** Aceptación del tratamiento de datos personales (Ley 29733). */
  aceptarConsentimiento(): Observable<void> {
    return this.http.post<void>(`${API}/consentimiento`, {});
  }

  /** Mis códigos de canje con su estado. */
  codigos(): Observable<CodigoCanje[]> {
    return this.http.get<CodigoCanje[]>(`${API}/canjes`);
  }

  avisos(pagina = 1, tamano = 10): Observable<Pagina<Aviso>> {
    return this.http.get<Pagina<Aviso>>(`${API}/notificaciones`, { params: { pagina, tamano } });
  }

  avisosNoLeidos(): Observable<{ no_leidas: number }> {
    return this.http.get<{ no_leidas: number }>(`${API}/notificaciones/no-leidas`);
  }

  marcarAvisosLeidos(): Observable<{ marcadas: number }> {
    return this.http.post<{ marcadas: number }>(`${API}/notificaciones/leer`, {});
  }
}
