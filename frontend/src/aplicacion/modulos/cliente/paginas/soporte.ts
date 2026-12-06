import { DatePipe } from '@angular/common';
import { Component, OnInit, inject, signal, viewChild } from '@angular/core';
import { RouterLink } from '@angular/router';
import { NuevoCaso } from '../../../servicios/casos';
import { mensajeDeError } from '../../../servicios/errores';
import { CasoResumen, Pagina } from '../../../modelos/portal';
import { FormularioCaso } from '../../../compartido/casos/formulario-caso';
import { InsigniaEstado } from '../../../compartido/componentes/insignia-estado';
import { Paginador } from '../../../compartido/componentes/paginador';
import { PortalClienteServicio } from '../portal-cliente.servicio';

@Component({
  selector: 'app-soporte',
  imports: [FormularioCaso, InsigniaEstado, Paginador, RouterLink, DatePipe],
  template: `
    <div class="pagina-cabecera">
      <div>
        <h1>Estamos para ayudarte</h1>
        <p>Cuéntanos lo que pasó. Tu experiencia es nuestra prioridad.</p>
      </div>
    </div>

    <div class="rejilla">
      <section class="tarjeta" aria-labelledby="t-registrar">
        <h2 id="t-registrar">Registrar una queja o solicitud</h2>
        @if (registrado()) {
          <p class="alerta alerta-exito" role="status">
            Registramos tu caso <strong>{{ registrado() }}</strong>. Te responderemos por este portal y verás el
            avance en "Mis casos".
          </p>
        }
        @if (error()) {
          <p class="alerta alerta-error" role="alert">{{ error() }}</p>
        }
        <app-formulario-caso [enviando]="enviando()" (enviar)="registrar($event)" />
      </section>

      <section class="tarjeta" aria-labelledby="t-casos">
        <h2 id="t-casos">Mis casos</h2>
        @if (casos(); as c) {
          @if (c.items.length > 0) {
            <ul class="casos">
              @for (caso of c.items; track caso.id_incidencia) {
                <li>
                  <a [routerLink]="['/cliente/soporte', caso.id_incidencia]">
                    <span class="texto-auxiliar">{{ caso.numero_caso }} · {{ caso.fecha_registro | date: 'd MMM y' }}</span>
                    <strong>{{ caso.asunto }}</strong>
                  </a>
                  <app-insignia-estado [estado]="caso.estado" />
                </li>
              }
            </ul>
            <app-paginador [pagina]="c.pagina" [tamano]="c.tamano" [total]="c.total" (cambiar)="cargarCasos($event)" />
          } @else {
            <p class="texto-secundario">Aún no registras casos. Cuando lo hagas, verás aquí su avance.</p>
          }
        } @else if (errorCasos()) {
          <p class="alerta alerta-error" role="alert">{{ errorCasos() }}</p>
        } @else {
          <p class="texto-secundario" role="status">Cargando tus casos…</p>
        }
      </section>
    </div>
  `,
  styles: `
    .rejilla {
      display: grid;
      grid-template-columns: minmax(0, 3fr) minmax(0, 2fr);
      gap: var(--espacio-4);
      align-items: start;
    }
    h2 { margin-bottom: var(--espacio-4); }
    .casos {
      list-style: none;
      margin: 0;
      padding: 0;
      li {
        display: flex;
        justify-content: space-between;
        align-items: center;
        gap: var(--espacio-3);
        padding: var(--espacio-3) 0;
        border-bottom: 1px solid var(--color-linea);
      }
      a {
        display: flex;
        flex-direction: column;
        color: var(--color-texto);
        font-weight: 400;
      }
      strong { font-weight: 500; }
    }
    @media (max-width: 900px) {
      .rejilla { grid-template-columns: 1fr; }
    }
  `,
})
export class Soporte implements OnInit {
  private readonly portal = inject(PortalClienteServicio);
  private readonly formulario = viewChild.required(FormularioCaso);

  readonly casos = signal<Pagina<CasoResumen> | null>(null);
  readonly errorCasos = signal<string | null>(null);
  readonly enviando = signal(false);
  readonly error = signal<string | null>(null);
  readonly registrado = signal<string | null>(null);

  ngOnInit(): void {
    this.cargarCasos(1);
  }

  cargarCasos(pagina: number): void {
    this.portal.misCasos(pagina).subscribe({
      next: (c) => this.casos.set(c),
      error: (e) => this.errorCasos.set(mensajeDeError(e, 'No se pudieron cargar tus casos.')),
    });
  }

  registrar(caso: NuevoCaso): void {
    this.enviando.set(true);
    this.error.set(null);
    this.registrado.set(null);
    this.portal.registrarCaso(caso).subscribe({
      next: (r) => {
        this.enviando.set(false);
        this.registrado.set(r.numero_caso);
        this.formulario().reiniciar();
        this.cargarCasos(1);
      },
      error: (e) => {
        this.enviando.set(false);
        this.error.set(mensajeDeError(e, 'No se pudo registrar tu caso. Intenta de nuevo.'));
      },
    });
  }
}
