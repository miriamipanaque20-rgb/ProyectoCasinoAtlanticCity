import { DatePipe } from '@angular/common';
import { Component, OnInit, inject, signal } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import { FormsModule } from '@angular/forms';
import { mensajeDeError } from '../../../servicios/errores';
import { Pagina } from '../../../modelos/portal';
import { Paginador } from '../../../compartido/componentes/paginador';
import { AdministracionServicio, FiltrosAuditoria, RegistroAuditoria } from '../administracion.servicio';

/** Bitácora de acciones sensibles (requisito `auditoria`): solo el Administrador. */
@Component({
  selector: 'app-auditoria-administracion',
  imports: [FormsModule, Paginador, DatePipe],
  template: `
    <div class="pagina-cabecera">
      <div>
        <h1>Auditoría</h1>
        <p>Quién hizo cada acción sensible, cuándo y sobre qué. Los registros no se pueden modificar.</p>
      </div>
    </div>

    <form class="tarjeta filtros" (ngSubmit)="cargar(1)" aria-label="Filtros de la bitácora">
      <div class="campo">
        <label for="desde">Desde</label>
        <input id="desde" name="desde" type="date" [(ngModel)]="filtros.desde" />
      </div>
      <div class="campo">
        <label for="hasta">Hasta</label>
        <input id="hasta" name="hasta" type="date" [(ngModel)]="filtros.hasta" />
      </div>
      <div class="campo">
        <label for="accion">Acción</label>
        <select id="accion" name="accion" [(ngModel)]="filtros.accion">
          <option value="">Todas las acciones</option>
          @for (a of acciones(); track a) {
            <option [value]="a">{{ a }}</option>
          }
        </select>
      </div>
      <div class="campo">
        <label for="texto">Usuario o detalle</label>
        <input id="texto" name="texto" type="search" [(ngModel)]="filtros.texto" maxlength="100" />
      </div>
      <button type="submit" class="btn btn-primario">Filtrar</button>
    </form>

    @if (error()) {
      <p class="alerta alerta-error" role="alert">{{ error() }}</p>
    }

    <section class="tarjeta" aria-labelledby="t-bitacora">
      <h2 id="t-bitacora" class="solo-lectores">Registros</h2>
      @if (registros(); as r) {
        @if (r.items.length > 0) {
          <ol class="bitacora">
            @for (a of r.items; track a.id_auditoria) {
              <li>
                <time class="cuando" [attr.datetime]="a.fecha">
                  <span class="dia">{{ a.fecha | date: 'd MMM y' }}</span>
                  <span class="hora">{{ a.fecha | date: 'HH:mm:ss' }}</span>
                </time>
                <div class="que">
                  <p class="accion">{{ a.accion }}@if (a.id_entidad) { <span class="sobre"> · {{ a.entidad }} {{ a.id_entidad }}</span>}</p>
                  <p class="quien">{{ a.actor }}</p>
                  @if (a.detalle) {
                    <p class="detalle texto-secundario">{{ a.detalle }}</p>
                  }
                </div>
              </li>
            }
          </ol>
          <app-paginador [pagina]="r.pagina" [tamano]="r.tamano" [total]="r.total" (cambiar)="cargar($event)" />
        } @else {
          <p class="vacio">No hay registros con estos filtros.</p>
        }
      } @else if (!error()) {
        <p class="texto-secundario" role="status">Cargando la bitácora…</p>
      }
    </section>
  `,
  styles: `
    .filtros { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)) auto; gap: var(--espacio-3); align-items: end;
      margin-bottom: var(--espacio-4); }
    .filtros .campo { margin-bottom: 0; }
    /* Línea de tiempo: la hora a la izquierda y la acción a la derecha, como un registro de seguridad */
    .bitacora { list-style: none; margin: 0; padding: 0; }
    .bitacora li { display: grid; grid-template-columns: 112px 1fr; gap: var(--espacio-4); padding: var(--espacio-3) 0;
      border-bottom: 1px solid var(--color-linea); }
    .bitacora li:last-child { border-bottom: none; }
    .cuando { display: flex; flex-direction: column; font-variant-numeric: tabular-nums; }
    .dia { font-weight: 600; }
    .hora { font-size: var(--texto-auxiliar); color: var(--color-texto-secundario); }
    .accion { font-weight: 600; }
    .sobre { font-weight: 400; color: var(--color-texto-secundario); }
    .quien { font-size: var(--texto-auxiliar); color: var(--color-accion); margin-top: 2px; }
    .detalle { margin-top: 2px; }
    @media (max-width: 900px) { .filtros { grid-template-columns: 1fr 1fr; } .filtros .btn { grid-column: 1 / -1; } }
    @media (max-width: 480px) { .filtros { grid-template-columns: 1fr; } .bitacora li { grid-template-columns: 1fr; gap: var(--espacio-1); }
      .cuando { flex-direction: row; gap: var(--espacio-2); } }
  `,
})
export class AuditoriaAdministracion implements OnInit {
  private readonly servicio = inject(AdministracionServicio);
  readonly acciones = toSignal(this.servicio.acciones(), { initialValue: [] as string[] });
  readonly registros = signal<Pagina<RegistroAuditoria> | null>(null);
  readonly error = signal<string | null>(null);
  filtros: FiltrosAuditoria = { desde: '', hasta: '', accion: '', texto: '' };

  ngOnInit(): void {
    this.cargar(1);
  }

  cargar(pagina: number): void {
    this.error.set(null);
    this.servicio.auditoria(this.filtros, pagina).subscribe({
      next: (r) => this.registros.set(r),
      error: (e) => this.error.set(mensajeDeError(e, 'No se pudo cargar la bitácora.')),
    });
  }
}
