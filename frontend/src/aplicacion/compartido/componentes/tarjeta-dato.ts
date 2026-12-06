import { Component, input } from '@angular/core';

/** Indicador: etiqueta, cifra grande y una línea de contexto. */
@Component({
  selector: 'app-tarjeta-dato',
  template: `
    <div class="tarjeta dato">
      <p class="texto-auxiliar">{{ etiqueta() }}</p>
      <p class="cifra">{{ valor() }}</p>
      @if (detalle()) {
        <p class="texto-auxiliar">{{ detalle() }}</p>
      }
    </div>
  `,
  styles: `
    .dato {
      display: flex;
      flex-direction: column;
      gap: var(--espacio-1);
      height: 100%;
    }
    .cifra {
      margin: var(--espacio-1) 0;
    }
  `,
})
export class TarjetaDato {
  readonly etiqueta = input.required<string>();
  readonly valor = input.required<string | number>();
  readonly detalle = input<string>();
}
