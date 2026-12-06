import { Component, computed, input, output } from '@angular/core';

/** Paginador simple: "N registros · Página X de Y" con anterior y siguiente. */
@Component({
  selector: 'app-paginador',
  template: `
    <nav class="paginador" aria-label="Paginación">
      <span class="texto-auxiliar">{{ total() }} {{ total() === 1 ? 'registro' : 'registros' }}</span>
      @if (paginas() > 1) {
        <div class="controles">
          <button type="button" class="btn-enlace" [disabled]="pagina() <= 1" (click)="cambiar.emit(pagina() - 1)">
            Anterior
          </button>
          <span class="texto-auxiliar">Página {{ pagina() }} de {{ paginas() }}</span>
          <button
            type="button"
            class="btn-enlace"
            [disabled]="pagina() >= paginas()"
            (click)="cambiar.emit(pagina() + 1)"
          >
            Siguiente
          </button>
        </div>
      }
    </nav>
  `,
  styles: `
    .paginador {
      display: flex;
      justify-content: space-between;
      align-items: center;
      gap: var(--espacio-3);
      padding-top: var(--espacio-3);
      flex-wrap: wrap;
    }
    .controles {
      display: flex;
      align-items: center;
      gap: var(--espacio-4);
    }
    button:disabled {
      color: var(--color-texto-secundario);
      cursor: default;
    }
  `,
})
export class Paginador {
  readonly pagina = input.required<number>();
  readonly tamano = input.required<number>();
  readonly total = input.required<number>();
  readonly cambiar = output<number>();
  readonly paginas = computed(() => Math.max(1, Math.ceil(this.total() / this.tamano())));
}
