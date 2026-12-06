import { HttpClient, HttpParams } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';
import { NuevoCaso, formularioCaso } from '../../servicios/casos';
import {
  CasoDetalle,
  CasoRegistrado,
  CasoResumen,
  ClientePerfil,
  EstadoCaso,
  Pagina,
  TipoCaso,
} from '../../modelos/portal';

const API = '/api/v1';

export interface ResumenServicio {
  casos_abiertos: number;
  resueltos_mes: number;
  horas_promedio: number | null;
  recientes: CasoResumen[];
}

export interface FiltrosBandeja {
  estado?: EstadoCaso | '';
  tipo?: TipoCaso | '';
  id_categoria?: number | null;
  texto?: string;
  pagina: number;
  tamano: number;
}

export type ClienteResumen = Omit<ClientePerfil, 'id_referente' | 'dni_referente' | 'nombre_referente'>;

export interface DatosContacto {
  nombres: string;
  apellidos: string;
  telefono: string;
  correo: string;
}

export interface NuevoCliente extends DatosContacto {
  dni: string;
  password: string;
  dni_referente: string | null;
  /** El cliente aceptó el tratamiento de sus datos personales (Ley 29733). */
  consentimiento: boolean;
}

export interface Visita {
  id_visita: number;
  fecha_visita: string;
  estado: string;
  juego: string | null;
  empleado: string | null;
}

export type TipoComprobante = 'Boleta' | 'Factura';

export interface NuevoComprobante {
  tipo: TipoComprobante;
  numero: string;
  fecha_emision: string;
  total: number;
}

export interface Comprobante {
  id_comprobante: number;
  tipo: TipoComprobante;
  numero: string;
  fecha_emision: string;
  total: string;
  puntos: number;
  estado: 'Vigente' | 'Anulado';
  motivo_anulacion: string | null;
  fecha_anulacion: string | null;
}

export interface Anulacion {
  id_comprobante: number;
  numero: string;
  puntos_descontados: number;
  saldo: number;
}

export interface ComprobanteRegistrado {
  id_comprobante: number;
  puntos: number;
  saldo: number;
}

export interface VisitaRegistrada {
  id_visita: number;
  puntos_otorgados: number;
  puntos_referente: number;
}

function parametros(valores: Record<string, string | number | null | undefined>): HttpParams {
  let params = new HttpParams();
  for (const [k, v] of Object.entries(valores)) {
    if (v !== null && v !== undefined && v !== '') params = params.set(k, String(v).trim());
  }
  return params;
}

@Injectable({ providedIn: 'root' })
export class ServicioClienteServicio {
  private readonly http = inject(HttpClient);

  // ------------------------------------------------------------ casos
  resumen(): Observable<ResumenServicio> {
    return this.http.get<ResumenServicio>(`${API}/casos/resumen`);
  }

  bandeja(filtros: FiltrosBandeja): Observable<Pagina<CasoResumen>> {
    return this.http.get<Pagina<CasoResumen>>(`${API}/casos`, { params: parametros({ ...filtros }) });
  }

  caso(id: number): Observable<CasoDetalle> {
    return this.http.get<CasoDetalle>(`${API}/casos/${id}`);
  }

  cambiarEstado(id: number, estado: EstadoCaso, respuesta: string | null, comentario: string | null) {
    return this.http.patch<CasoDetalle>(`${API}/casos/${id}/estado`, { estado, respuesta, comentario });
  }

  /** Comentario al cliente sin cambiar el estado; el cliente recibe un aviso. */
  comentarCaso(id: number, comentario: string): Observable<CasoDetalle> {
    return this.http.post<CasoDetalle>(`${API}/casos/${id}/comentarios`, { comentario });
  }

  registrarCaso(idCliente: number, caso: NuevoCaso): Observable<CasoRegistrado> {
    return this.http.post<CasoRegistrado>(`${API}/casos`, formularioCaso(caso, { id_cliente: String(idCliente) }));
  }

  // ------------------------------------------------------------ clientes
  buscarClientes(texto: string, pagina = 1, tamano = 10): Observable<Pagina<ClienteResumen>> {
    return this.http.get<Pagina<ClienteResumen>>(`${API}/clientes`, { params: parametros({ texto, pagina, tamano }) });
  }

  cliente(id: number): Observable<ClientePerfil> {
    return this.http.get<ClientePerfil>(`${API}/clientes/${id}`);
  }

  registrarCliente(datos: NuevoCliente): Observable<ClientePerfil> {
    return this.http.post<ClientePerfil>(`${API}/clientes`, datos);
  }

  actualizarCliente(id: number, datos: DatosContacto): Observable<ClientePerfil> {
    return this.http.put<ClientePerfil>(`${API}/clientes/${id}`, datos);
  }

  visitas(idCliente: number, pagina = 1): Observable<Pagina<Visita>> {
    return this.http.get<Pagina<Visita>>(`${API}/clientes/${idCliente}/visitas`, { params: { pagina, tamano: 5 } });
  }

  registrarVisita(idCliente: number, idJuego: number | null): Observable<VisitaRegistrada> {
    return this.http.post<VisitaRegistrada>(`${API}/clientes/${idCliente}/visitas`, { id_juego: idJuego });
  }

  comprobantes(idCliente: number): Observable<Comprobante[]> {
    return this.http.get<Comprobante[]>(`${API}/clientes/${idCliente}/comprobantes`);
  }

  registrarComprobante(idCliente: number, datos: NuevoComprobante): Observable<ComprobanteRegistrado> {
    return this.http.post<ComprobanteRegistrado>(`${API}/clientes/${idCliente}/comprobantes`, datos);
  }

  /** Anula un comprobante con motivo; descuenta los puntos que abonó (requisito `comprobantes`). */
  anularComprobante(idCliente: number, idComprobante: number, motivo: string): Observable<Anulacion> {
    return this.http.post<Anulacion>(`${API}/clientes/${idCliente}/comprobantes/${idComprobante}/anular`, { motivo });
  }

  /** Solo el Administrador: suma o resta puntos con motivo (requisito `puntos-cliente`). */
  ajustarPuntos(idCliente: number, puntos: number, motivo: string): Observable<{ saldo: number }> {
    return this.http.post<{ saldo: number }>(`${API}/clientes/${idCliente}/puntos/ajustes`, { puntos, motivo });
  }

  /** Contraseña temporal para un cliente que olvidó la suya; deberá cambiarla al ingresar. */
  restablecerContrasena(idCliente: number, password: string): Observable<void> {
    return this.http.post<void>(`${API}/clientes/${idCliente}/restablecer-contrasena`, { password });
  }

  /** Solo el Administrador: bloquea (Inactivo) o desbloquea (Activo) el acceso de un usuario. */
  cambiarEstadoUsuario(idUsuario: number, estado: 'Activo' | 'Inactivo'): Observable<unknown> {
    return this.http.post(`${API}/admin/usuarios/${idUsuario}/estado`, { estado });
  }

  /** Da acceso al portal a un cliente Inactivo (por ejemplo, importado por CSV). */
  activarCliente(idCliente: number, password: string): Observable<ClientePerfil> {
    return this.http.post<ClientePerfil>(`${API}/clientes/${idCliente}/activar`, { password });
  }

  casosDeCliente(idCliente: number, pagina = 1): Observable<Pagina<CasoResumen>> {
    return this.http.get<Pagina<CasoResumen>>(`${API}/clientes/${idCliente}/casos`, { params: { pagina, tamano: 5 } });
  }
}
