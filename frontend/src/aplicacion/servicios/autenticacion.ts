import { HttpClient } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable, tap } from 'rxjs';
import { Gerencia, SesionOut } from '../modelos/autenticacion';
import { SesionServicio } from '../sesion/sesion.servicio';

const API = '/api/v1';

@Injectable({ providedIn: 'root' })
export class AutenticacionServicio {
  private readonly http = inject(HttpClient);
  private readonly sesion = inject(SesionServicio);

  gerencias(): Observable<Gerencia[]> {
    return this.http.get<Gerencia[]>(`${API}/catalogos/gerencias`);
  }

  ingresarCliente(correo: string, password: string): Observable<SesionOut> {
    return this.http
      .post<SesionOut>(`${API}/auth/login-cliente`, { correo, password })
      .pipe(tap((s) => this.sesion.iniciar(s)));
  }

  ingresarEmpleado(idGerencia: number, codigo: string, password: string): Observable<SesionOut> {
    return this.http
      .post<SesionOut>(`${API}/auth/login-empleado`, { id_gerencia: idGerencia, codigo_empleado: codigo, password })
      .pipe(tap((s) => this.sesion.iniciar(s)));
  }
}
