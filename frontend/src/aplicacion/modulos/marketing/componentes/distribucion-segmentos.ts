import { Component, computed, input } from '@angular/core';
import { SegmentoResumen } from '../../../modelos/marketing';

/** Barras horizontales con la cantidad de clientes de cada segmento. */
@Component({
  selector: 'app-distribucion-segmentos',
  template: `
    <ul class="barras">
      @for (s of segmentos(); track s.id_segmento) {
        <li>
          <div class="fila">
            <span>{{ s.segmento }}</span>
            <span class="cuenta">{{ s.clientes }} {{ s.clientes === 1 ? 'cliente' : 'clientes' }}</span>
          </div>
          <div class="pista" role="presentation">
            <div class="barra" [style.width.%]="porcentaje(s.clientes)"></div>
          </div>
        </li>
      }
    </ul>
  `,
  styles: `
    .barras { list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: var(--espacio-4); }
    .fila { display: flex; justify-content: space-between; font-size: var(--texto-auxiliar); margin-bottom: 6px; }
    .cuenta { font-weight: 500; font-variant-numeric: tabular-nums; }
    .pista { height: 8px; border-radius: 999px; background: var(--color-linea); overflow: hidden; }
    .barra { height: 100%; border-radius: 999px; background: var(--color-accion); min-width: 2px; }
  `,
})
export class DistribucionSegmentos {
  readonly segmentos = input.required<SegmentoResumen[]>();
  private readonly total = computed(() => this.segmentos().reduce((t, s) => t + s.clientes, 0));

  porcentaje(clientes: number): number {
    return this.total() ? Math.round((clientes / this.total()) * 100) : 0;
  }
}
