import { HttpClient, HttpParams } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';
import { Gerencia } from '../../modelos/autenticacion';
import { Pagina } from '../../modelos/portal';

const API = '/api/v1';

export interface Empleado {
  id_empleado: number;
  codigo_empleado: string;
  nombres: string;
  apellidos: string;
  cargo: string;
  id_gerencia: number;
  gerencia: string;
  id_usuario: number;
  correo: string;
  estado: 'Activo' | 'Inactivo';
  bloqueado_por_intentos: boolean;
  debe_cambiar_password: boolean;
}

export interface NuevoEmpleado {
  nombres: string;
  apellidos: string;
  cargo: string;
  id_gerencia: number;
  correo: string;
  password: string;
}

export interface RegistroAuditoria {
  id_auditoria: number;
  fecha: string;
  id_usuario: number | null;
  actor: string;
  accion: string;
  entidad: string | null;
  id_entidad: string | null;
  detalle: string | null;
}

export interface FiltrosAuditoria {
  desde: string;
  hasta: string;
  accion: string;
  texto: string;
}

function parametros(valores: Record<string, string | number | null | undefined>): HttpParams {
  let params = new HttpParams();
  for (const [k, v] of Object.entries(valores)) {
    if (v !== null && v !== undefined && v !== '') params = params.set(k, String(v).trim());
  }
  return params;
}

/** Administración: empleados, bloqueo de accesos y bitácora (requisitos `cuentas-usuarios` y `auditoria`). */
@Injectable({ providedIn: 'root' })
export class AdministracionServicio {
  private readonly http = inject(HttpClient);

  gerencias(): Observable<Gerencia[]> {
    return this.http.get<Gerencia[]>(`${API}/catalogos/gerencias`);
  }

  empleados(idGerencia: number | null, texto: string, pagina: number, tamano = 20): Observable<Pagina<Empleado>> {
    return this.http.get<Pagina<Empleado>>(`${API}/admin/empleados`, {
      params: parametros({ id_gerencia: idGerencia, texto, pagina, tamano }),
    });
  }

  registrarEmpleado(datos: NuevoEmpleado): Observable<{ id_empleado: number; codigo_empleado: string; id_usuario: number }> {
    return this.http.post<{ id_empleado: number; codigo_empleado: string; id_usuario: number }>(`${API}/admin/empleados`, datos);
  }

  cambiarEstado(idUsuario: number, estado: 'Activo' | 'Inactivo'): Observable<unknown> {
    return this.http.post(`${API}/admin/usuarios/${idUsuario}/estado`, { estado });
  }

  restablecer(idUsuario: number, password: string): Observable<void> {
    return this.http.post<void>(`${API}/admin/usuarios/${idUsuario}/restablecer-contrasena`, { password });
  }

  acciones(): Observable<string[]> {
    return this.http.get<string[]>(`${API}/admin/auditoria/acciones`);
  }

  auditoria(filtros: FiltrosAuditoria, pagina: number, tamano = 20): Observable<Pagina<RegistroAuditoria>> {
    return this.http.get<Pagina<RegistroAuditoria>>(`${API}/admin/auditoria`, {
      params: parametros({ ...filtros, pagina, tamano }),
    });
  }
}
