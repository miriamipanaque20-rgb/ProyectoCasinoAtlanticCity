import { Component, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router, RouterLink } from '@angular/router';
import { NuevoCaso } from '../../../servicios/casos';
import { mensajeDeError } from '../../../servicios/errores';
import { FormularioCaso } from '../../../compartido/casos/formulario-caso';
import { ClienteResumen, ServicioClienteServicio } from '../servicio-cliente.servicio';

/** Registro de un caso a nombre de un cliente (por ejemplo, en recepción). */
@Component({
  selector: 'app-nuevo-caso-servicio',
  imports: [FormularioCaso, FormsModule, RouterLink],
  template: `
    <a routerLink="/servicio-cliente/casos" class="volver">Volver a casos</a>
    <div class="pagina-cabecera">
      <div>
        <h1>Crear caso</h1>
        <p>Registra una queja, solicitud o problema a nombre de un cliente.</p>
      </div>
    </div>

    <div class="rejilla">
      <section class="tarjeta" aria-labelledby="t-cliente">
        <h2 id="t-cliente">1. Cliente</h2>
        @if (cliente(); as c) {
          <p><strong>{{ c.nombres }} {{ c.apellidos }}</strong></p>
          <p class="texto-auxiliar">DNI {{ c.dni }} · {{ c.correo }}</p>
          <button type="button" class="btn-enlace cambiar" (click)="cliente.set(null)">Elegir otro cliente</button>
        } @else {
          <form class="buscar" (ngSubmit)="buscar()">
            <div class="campo">
              <label for="buscar-cliente">DNI, nombre o correo</label>
              <input id="buscar-cliente" type="search" name="texto" [(ngModel)]="texto" maxlength="100" />
            </div>
            <button type="submit" class="btn btn-secundario">Buscar</button>
          </form>
          @if (resultados().length > 0) {
            <ul class="resultados">
              @for (c of resultados(); track c.id_cliente) {
                <li>
                  <span>{{ c.nombres }} {{ c.apellidos }} <small class="texto-auxiliar">· DNI {{ c.dni }}</small></span>
                  <button type="button" class="btn-enlace" (click)="cliente.set(c)">Elegir</button>
                </li>
              }
            </ul>
          } @else if (buscado()) {
            <p class="texto-secundario">No hay clientes con ese dato. <a routerLink="/servicio-cliente/clientes/nuevo">Registrar cliente</a></p>
          }
        }
      </section>

      <section class="tarjeta" aria-labelledby="t-caso">
        <h2 id="t-caso">2. Caso</h2>
        @if (error()) {
          <p class="alerta alerta-error" role="alert">{{ error() }}</p>
        }
        @if (cliente()) {
          <app-formulario-caso textoBoton="Crear caso" [enviando]="enviando()" (enviar)="registrar($event)" />
        } @else {
          <p class="texto-secundario">Primero elige el cliente.</p>
        }
      </section>
    </div>
  `,
  styles: `
    .volver { display: inline-block; margin-bottom: var(--espacio-4); }
    .rejilla { display: grid; grid-template-columns: minmax(0, 2fr) minmax(0, 3fr); gap: var(--espacio-4); align-items: start; }
    h2 { font-size: var(--texto-titulo-tarjeta); margin-bottom: var(--espacio-4); }
    .buscar { display: flex; gap: var(--espacio-3); align-items: end; }
    .buscar .campo { flex: 1; }
    .buscar .btn { margin-bottom: var(--espacio-4); }
    .resultados { list-style: none; margin: 0; padding: 0; }
    .resultados li { display: flex; justify-content: space-between; gap: var(--espacio-3); padding: var(--espacio-2) 0;
      border-bottom: 1px solid var(--color-linea); }
    .cambiar { margin-top: var(--espacio-3); }
    @media (max-width: 900px) { .rejilla { grid-template-columns: 1fr; } }
  `,
})
export class NuevoCasoServicio {
  private readonly servicio = inject(ServicioClienteServicio);
  private readonly router = inject(Router);
  texto = '';
  readonly resultados = signal<ClienteResumen[]>([]);
  readonly buscado = signal(false);
  readonly cliente = signal<ClienteResumen | null>(null);
  readonly enviando = signal(false);
  readonly error = signal<string | null>(null);

  buscar(): void {
    if (!this.texto.trim()) return;
    this.servicio.buscarClientes(this.texto).subscribe({
      next: (r) => {
        this.resultados.set(r.items);
        this.buscado.set(true);
      },
      error: (e) => this.error.set(mensajeDeError(e)),
    });
  }

  registrar(caso: NuevoCaso): void {
    const c = this.cliente();
    if (!c) return;
    this.enviando.set(true);
    this.error.set(null);
    this.servicio.registrarCaso(c.id_cliente, caso).subscribe({
      next: (r) => this.router.navigate(['/servicio-cliente/casos', r.id_incidencia]),
      error: (e) => {
        this.enviando.set(false);
        this.error.set(mensajeDeError(e, 'No se pudo crear el caso.'));
      },
    });
  }
}
