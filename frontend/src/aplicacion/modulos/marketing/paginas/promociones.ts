import { DatePipe, DecimalPipe } from '@angular/common';
import { Component, OnInit, computed, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { mensajeDeError } from '../../../servicios/errores';
import { ESTADOS_PROMOCION, EstadoPromocion, PromocionGestion } from '../../../modelos/marketing';
import { Pagina } from '../../../modelos/portal';
import { SesionServicio } from '../../../sesion/sesion.servicio';
import { InsigniaEstado } from '../../../compartido/componentes/insignia-estado';
import { Paginador } from '../../../compartido/componentes/paginador';
import { MarketingServicio } from '../marketing.servicio';

@Component({
  selector: 'app-promociones-marketing',
  imports: [RouterLink, InsigniaEstado, Paginador, DatePipe, DecimalPipe],
  template: `
    <div class="pagina-cabecera">
      <div>
        <h1>Promociones</h1>
        <p>{{ esAdmin() ? 'Revisa y aprueba las promociones de Marketing.' : 'Crea promociones para cada nivel de cliente.' }}</p>
      </div>
      <a routerLink="/marketing/promociones/nueva" class="btn btn-primario">Crear promoción</a>
    </div>

    <div class="estados" role="group" aria-label="Filtrar por estado">
      <button type="button" class="chip" [class.activo]="estado() === null" [attr.aria-pressed]="estado() === null"
        (click)="filtrar(null)">Todas</button>
      @for (e of estados; track e) {
        <button type="button" class="chip" [class.activo]="estado() === e" [attr.aria-pressed]="estado() === e"
          (click)="filtrar(e)">{{ e === 'Borrador' ? 'Por aprobar' : e }}</button>
      }
    </div>

    @if (error()) {
      <p class="alerta alerta-error" role="alert">{{ error() }}</p>
    }

    <section class="tarjeta" aria-label="Lista de promociones">
      @if (resultado(); as r) {
        @if (r.items.length > 0) {
          <div class="tabla-contenedor">
            <table class="tabla">
              <thead>
                <tr>
                  <th scope="col">Promoción</th>
                  <th scope="col">Segmentos</th>
                  <th scope="col">Vigencia</th>
                  <th scope="col" class="num">Puntos</th>
                  <th scope="col" class="num">Cupos</th>
                  <th scope="col" class="num">Canjes</th>
                  <th scope="col">Estado</th>
                </tr>
              </thead>
              <tbody>
                @for (p of r.items; track p.id_promocion) {
                  <tr>
                    <td>
                      <a [routerLink]="['/marketing/promociones', p.id_promocion]">{{ p.nombre }}</a>
                      <span class="texto-auxiliar bloque">{{ p.codigo }} · {{ p.descuento | number: '1.0-2' }}%
                        {{ p.aplica_a === 'Todos' ? '' : 'en ' + p.aplica_a }}</span>
                      @if (p.estado === 'Borrador' && p.observacion_revision) {
                        <span class="devuelta">Devuelta con observación</span>
                      }
                      @if (p.estado === 'Suspendida' && p.motivo_suspension) {
                        <span class="texto-auxiliar bloque">Motivo: {{ p.motivo_suspension }}</span>
                      }
                    </td>
                    <td>
                      {{ p.segmentos }}
                      @if (p.juego) {
                        <span class="texto-auxiliar bloque">Solo {{ p.juego }}</span>
                      }
                    </td>
                    <td class="sin-salto">{{ p.fecha_inicio | date: 'd MMM' }} – {{ p.fecha_fin | date: 'd MMM y' }}</td>
                    <td class="num">{{ p.puntos_requeridos | number }}</td>
                    <td class="num">{{ p.cupos_disponibles }} / {{ p.cupos }}</td>
                    <td class="num">{{ p.canjes }}</td>
                    <td><app-insignia-estado [estado]="p.estado" [texto]="p.estado === 'Borrador' ? 'Por aprobar' : p.estado" /></td>
                  </tr>
                }
              </tbody>
            </table>
          </div>
          <app-paginador [pagina]="r.pagina" [tamano]="r.tamano" [total]="r.total" (cambiar)="cargar($event)" />
        } @else {
          <div class="vacio">
            <p>{{ estado() ? 'No hay promociones en este estado.' : 'Aún no hay promociones.' }}</p>
            <a routerLink="/marketing/promociones/nueva" class="btn btn-secundario">Crear promoción</a>
          </div>
        }
      } @else if (!error()) {
        <p class="texto-secundario" role="status">Cargando promociones…</p>
      }
    </section>
  `,
  styles: `
    .estados { display: flex; flex-wrap: wrap; gap: var(--espacio-2); margin-bottom: var(--espacio-4); }
    .chip { padding: 6px 14px; border-radius: 999px; border: 1px solid var(--color-borde-boton); background: var(--color-tarjeta);
      color: var(--color-texto); font: 500 var(--texto-auxiliar) var(--fuente-cuerpo); cursor: pointer; }
    .chip.activo { background: var(--estado-info-fondo); border-color: var(--color-accion); color: var(--color-accion); }
    .bloque { display: block; }
    .devuelta { display: inline-block; margin-top: 2px; font-size: var(--texto-auxiliar); color: var(--estado-alerta-texto); }
  `,
})
export class PromocionesMarketing implements OnInit {
  private readonly servicio = inject(MarketingServicio);
  private readonly sesion = inject(SesionServicio);
  readonly esAdmin = computed(() => this.sesion.usuario()?.rol === 'Administrador');
  readonly estados = ESTADOS_PROMOCION;
  readonly estado = signal<EstadoPromocion | null>(null);
  readonly resultado = signal<Pagina<PromocionGestion> | null>(null);
  readonly error = signal<string | null>(null);

  ngOnInit(): void {
    // El Administrador entra directo a lo que espera su aprobación
    if (this.esAdmin()) this.estado.set('Borrador');
    this.cargar(1);
  }

  filtrar(estado: EstadoPromocion | null): void {
    this.estado.set(estado);
    this.cargar(1);
  }

  cargar(pagina: number): void {
    this.error.set(null);
    this.servicio.promociones(this.estado(), pagina).subscribe({
      next: (r) => this.resultado.set(r),
      error: (e) => this.error.set(mensajeDeError(e, 'No se pudieron cargar las promociones.')),
    });
  }
}
