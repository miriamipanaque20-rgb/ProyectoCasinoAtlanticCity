import { Component, OnInit, inject, signal } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import { NonNullableFormBuilder, ReactiveFormsModule } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { CatalogosServicio } from '../../../servicios/catalogos';
import { mensajeDeError } from '../../../servicios/errores';
import { CasoResumen, EstadoCaso, Pagina, TIPOS_CASO, TipoCaso } from '../../../modelos/portal';
import { Paginador } from '../../../compartido/componentes/paginador';
import { TablaCasos } from '../componentes/tabla-casos';
import { ServicioClienteServicio } from '../servicio-cliente.servicio';

@Component({
  selector: 'app-bandeja-casos',
  imports: [ReactiveFormsModule, RouterLink, TablaCasos, Paginador],
  template: `
    <div class="pagina-cabecera">
      <div>
        <h1>Casos</h1>
        <p>Quejas, solicitudes y problemas de los clientes.</p>
      </div>
      <a routerLink="/servicio-cliente/casos/nuevo" class="btn btn-primario">Crear caso</a>
    </div>

    <form class="tarjeta filtros" [formGroup]="filtros" (ngSubmit)="cargar(1)" aria-label="Filtros de casos">
      <div class="campo">
        <label for="texto">Buscar</label>
        <input id="texto" type="search" formControlName="texto" placeholder="Número de caso o cliente" maxlength="100" />
      </div>
      <div class="campo">
        <label for="estado">Estado</label>
        <select id="estado" formControlName="estado">
          <option value="">Todos</option>
          @for (e of estados; track e) {
            <option [value]="e">{{ e }}</option>
          }
        </select>
      </div>
      <div class="campo">
        <label for="tipo">Tipo</label>
        <select id="tipo" formControlName="tipo">
          <option value="">Todos</option>
          @for (t of tipos; track t) {
            <option [value]="t">{{ t }}</option>
          }
        </select>
      </div>
      <div class="campo">
        <label for="categoria">Categoría</label>
        <select id="categoria" formControlName="id_categoria">
          <option [ngValue]="null">Todas</option>
          @for (c of categorias(); track c.id_categoria) {
            <option [ngValue]="c.id_categoria">{{ c.nombre }}</option>
          }
        </select>
      </div>
      <div class="acciones">
        <button type="submit" class="btn btn-primario">Aplicar filtros</button>
      </div>
    </form>

    @if (error()) {
      <p class="alerta alerta-error" role="alert">{{ error() }}</p>
    }

    <section class="tarjeta" aria-label="Lista de casos">
      @if (resultado(); as r) {
        @if (r.items.length > 0) {
          <app-tabla-casos [casos]="r.items" />
          <app-paginador [pagina]="r.pagina" [tamano]="r.tamano" [total]="r.total" (cambiar)="cargar($event)" />
        } @else {
          <p class="vacio">Ningún caso coincide con estos filtros.</p>
        }
      } @else if (!error()) {
        <p class="texto-secundario" role="status">Cargando casos…</p>
      }
    </section>
  `,
  styles: `
    .filtros {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(170px, 1fr));
      gap: 0 var(--espacio-4);
      align-items: end;
      margin-bottom: var(--espacio-4);
    }
    .acciones { margin-bottom: var(--espacio-4); }
  `,
})
export class BandejaCasos implements OnInit {
  private readonly servicio = inject(ServicioClienteServicio);
  private readonly fb = inject(NonNullableFormBuilder);
  readonly categorias = toSignal(inject(CatalogosServicio).categorias(), { initialValue: [] });
  readonly estados: EstadoCaso[] = ['Pendiente', 'En proceso', 'Resuelta'];
  readonly tipos = TIPOS_CASO;
  readonly resultado = signal<Pagina<CasoResumen> | null>(null);
  readonly error = signal<string | null>(null);

  readonly filtros = this.fb.group({
    texto: [''],
    estado: ['' as EstadoCaso | ''],
    tipo: ['' as TipoCaso | ''],
    id_categoria: [null as number | null],
  });

  ngOnInit(): void {
    this.cargar(1);
  }

  cargar(pagina: number): void {
    this.error.set(null);
    this.servicio.bandeja({ ...this.filtros.getRawValue(), pagina, tamano: 20 }).subscribe({
      next: (r) => this.resultado.set(r),
      error: (e) => this.error.set(mensajeDeError(e, 'No se pudieron cargar los casos.')),
    });
  }
}
