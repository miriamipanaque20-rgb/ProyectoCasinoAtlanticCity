import { DatePipe, DecimalPipe } from '@angular/common';
import { Component, OnInit, computed, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { mensajeDeError } from '../../../servicios/errores';
import { CodigoCanje } from '../../../modelos/portal';
import { InsigniaEstado } from '../../../compartido/componentes/insignia-estado';
import { CuponCanje } from '../componentes/cupon-canje';
import { PortalClienteServicio } from '../portal-cliente.servicio';

/** Mis códigos (requisito `codigos-canje`): los disponibles como cupones y el resto como historial. */
@Component({
  selector: 'app-mis-codigos',
  imports: [CuponCanje, InsigniaEstado, DatePipe, DecimalPipe, RouterLink],
  template: `
    <div class="pagina-cabecera">
      <div>
        <h1>Mis códigos</h1>
        <p>Presenta el código en la caja del casino para recibir el descuento en tu próximo pago.</p>
      </div>
    </div>

    @if (error()) {
      <p class="alerta alerta-error" role="alert">{{ error() }}</p>
    }

    @if (codigos(); as lista) {
      <section aria-labelledby="t-disponibles">
        <h2 id="t-disponibles">Por usar</h2>
        @if (disponibles().length > 0) {
          <div class="cupones">
            @for (c of disponibles(); track c.id_canje) {
              <app-cupon-canje [codigo]="c.codigo!" [descuento]="c.descuento" [promocion]="c.promocion" [vence]="c.vence"
                [aplicaA]="c.aplica_a" [tope]="c.tope_descuento" />
            }
          </div>
        } @else {
          <div class="tarjeta vacio">
            <p>No tienes códigos por usar. Cuando uses una promoción, su código aparecerá aquí.</p>
            <a routerLink="/cliente/promociones" class="btn btn-primario">Ver mis promociones</a>
          </div>
        }
      </section>

      @if (historial().length > 0) {
        <section class="tarjeta historial" aria-labelledby="t-historial">
          <h2 id="t-historial">Usados y vencidos</h2>
          <div class="tabla-contenedor">
            <table class="tabla">
              <thead>
                <tr>
                  <th scope="col">Promoción</th>
                  <th scope="col">Código</th>
                  <th scope="col" class="num">Descuento</th>
                  <th scope="col">Canjeado</th>
                  <th scope="col">Estado</th>
                </tr>
              </thead>
              <tbody>
                @for (c of historial(); track c.id_canje) {
                  <tr>
                    <td>{{ c.promocion }}</td>
                    <td class="sin-salto">{{ c.codigo ?? 'Sin código' }}</td>
                    <td class="num">{{ c.descuento | number: '1.0-0' }}%</td>
                    <td class="sin-salto">{{ c.fecha_canje | date: 'd MMM y' }}</td>
                    <td>
                      <app-insignia-estado [estado]="c.estado_codigo === 'Usado' ? 'Finalizada' : 'Pendiente'" [texto]="textoEstado(c)" />
                    </td>
                  </tr>
                }
              </tbody>
            </table>
          </div>
        </section>
      }
    } @else if (!error()) {
      <p class="texto-secundario" role="status">Cargando tus códigos…</p>
    }
  `,
  styles: `
    h2 { font-size: var(--texto-titulo-seccion); margin-bottom: var(--espacio-3); }
    .cupones { display: grid; grid-template-columns: repeat(auto-fill, minmax(340px, 1fr)); gap: var(--espacio-5) var(--espacio-4);
      margin-bottom: var(--espacio-6); padding-top: var(--espacio-2); }
    .vacio { margin-bottom: var(--espacio-6); }
    .historial h2 { font-size: var(--texto-titulo-tarjeta); }
    @media (max-width: 480px) { .cupones { grid-template-columns: 1fr; } }
  `,
})
export class MisCodigos implements OnInit {
  private readonly portal = inject(PortalClienteServicio);
  readonly codigos = signal<CodigoCanje[] | null>(null);
  readonly error = signal<string | null>(null);
  readonly disponibles = computed(() => (this.codigos() ?? []).filter((c) => c.estado_codigo === 'Disponible' && c.codigo));
  readonly historial = computed(() => (this.codigos() ?? []).filter((c) => c.estado_codigo !== 'Disponible'));

  ngOnInit(): void {
    this.portal.codigos().subscribe({
      next: (c) => this.codigos.set(c),
      error: (e) => this.error.set(mensajeDeError(e, 'No se pudieron cargar tus códigos.')),
    });
  }

  textoEstado(c: CodigoCanje): string {
    if (c.estado_codigo === 'Vencido') return 'Vencido';
    if (!c.codigo) return 'Usado';
    return c.fecha_uso ? `Usado el ${new Date(c.fecha_uso).toLocaleDateString('es-PE', { day: 'numeric', month: 'short' })}` : 'Usado';
  }
}
