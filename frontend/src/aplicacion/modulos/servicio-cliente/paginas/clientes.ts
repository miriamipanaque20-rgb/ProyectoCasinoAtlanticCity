import { DecimalPipe } from '@angular/common';
import { Component, OnInit, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { mensajeDeError } from '../../../servicios/errores';
import { Pagina } from '../../../modelos/portal';
import { Paginador } from '../../../compartido/componentes/paginador';
import { ClienteResumen, ServicioClienteServicio } from '../servicio-cliente.servicio';

@Component({
  selector: 'app-lista-clientes',
  imports: [FormsModule, RouterLink, Paginador, DecimalPipe],
  template: `
    <div class="pagina-cabecera">
      <div>
        <h1>Clientes</h1>
        <p>Un solo perfil por cliente: contacto, nivel, puntos, visitas y casos.</p>
      </div>
      <a routerLink="/servicio-cliente/clientes/nuevo" class="btn btn-primario">Registrar cliente</a>
    </div>

    <form class="tarjeta buscar" (ngSubmit)="cargar(1)" role="search">
      <div class="campo">
        <label for="texto">Buscar cliente</label>
        <input id="texto" type="search" name="texto" [(ngModel)]="texto" maxlength="100"
          placeholder="DNI completo, nombre, apellido o correo" />
      </div>
      <button type="submit" class="btn btn-secundario">Buscar</button>
    </form>

    @if (error()) {
      <p class="alerta alerta-error" role="alert">{{ error() }}</p>
    }

    <section class="tarjeta" aria-label="Resultados">
      @if (resultado(); as r) {
        @if (r.items.length > 0) {
          <div class="tabla-contenedor">
            <table class="tabla">
              <thead>
                <tr>
                  <th scope="col">Cliente</th>
                  <th scope="col">DNI</th>
                  <th scope="col">Correo</th>
                  <th scope="col">Nivel</th>
                  <th scope="col" class="num">Puntos</th>
                </tr>
              </thead>
              <tbody>
                @for (c of r.items; track c.id_cliente) {
                  <tr>
                    <td><a [routerLink]="['/servicio-cliente/clientes', c.id_cliente]">{{ c.nombres }} {{ c.apellidos }}</a></td>
                    <td>{{ c.dni }}</td>
                    <td>{{ c.correo }}</td>
                    <td>{{ c.segmento ?? 'Sin nivel' }}</td>
                    <td class="num">{{ c.saldo | number }}</td>
                  </tr>
                }
              </tbody>
            </table>
          </div>
          <app-paginador [pagina]="r.pagina" [tamano]="r.tamano" [total]="r.total" (cambiar)="cargar($event)" />
        } @else {
          <div class="vacio">
            <p>No hay clientes que coincidan con "{{ texto }}".</p>
            <a routerLink="/servicio-cliente/clientes/nuevo" class="btn btn-secundario">Registrar cliente</a>
          </div>
        }
      } @else if (!error()) {
        <p class="texto-secundario" role="status">Cargando clientes…</p>
      }
    </section>
  `,
  styles: `
    .buscar { display: flex; gap: var(--espacio-3); align-items: end; margin-bottom: var(--espacio-4); }
    .buscar .campo { flex: 1; }
    .buscar .btn { margin-bottom: var(--espacio-4); }
  `,
})
export class ListaClientes implements OnInit {
  private readonly servicio = inject(ServicioClienteServicio);
  texto = '';
  readonly resultado = signal<Pagina<ClienteResumen> | null>(null);
  readonly error = signal<string | null>(null);

  ngOnInit(): void {
    this.cargar(1);
  }

  cargar(pagina: number): void {
    this.error.set(null);
    this.servicio.buscarClientes(this.texto, pagina, 20).subscribe({
      next: (r) => this.resultado.set(r),
      error: (e) => this.error.set(mensajeDeError(e, 'No se pudo cargar la lista de clientes.')),
    });
  }
}
