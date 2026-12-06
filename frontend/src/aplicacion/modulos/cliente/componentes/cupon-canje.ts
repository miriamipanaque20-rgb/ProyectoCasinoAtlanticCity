import { DatePipe, DecimalPipe } from '@angular/common';
import { Component, computed, input, signal } from '@angular/core';
import { AplicaA, EstadoCodigo, textoAlcance } from '../../../modelos/portal';

/**
 * Cupón con el código de canje (requisito `codigos-canje`). El talón muestra el % de descuento y la parte
 * principal el código en grande, para dictarlo o escribirlo en la caja.
 */
@Component({
  selector: 'app-cupon-canje',
  imports: [DatePipe, DecimalPipe],
  template: `
    <article class="cupon" [class.apagado]="estado() !== 'Disponible'" [attr.aria-label]="'Código de canje ' + codigo()">
      <div class="talon">
        <span class="porcentaje">{{ descuento() | number: '1.0-0' }}%</span>
        <span class="leyenda">de descuento</span>
      </div>
      <div class="cuerpo">
        <p class="promocion">{{ promocion() }}</p>
        <p class="codigo">{{ codigo() }}</p>
        <p class="alcance">{{ alcance() }}</p>
        <p class="detalle">
          @switch (estado()) {
            @case ('Disponible') { Válido hasta el {{ vence() | date: "d 'de' MMMM 'de' y" }} · preséntalo en caja }
            @case ('Usado') { Usado{{ fechaUso() ? ' el ' + (fechaUso() | date: "d 'de' MMMM, HH:mm") : '' }} }
            @case ('Vencido') { Venció el {{ vence() | date: "d 'de' MMMM 'de' y" }} sin usarse }
          }
        </p>
        @if (estado() === 'Disponible') {
          <button type="button" class="btn btn-secundario copiar" (click)="copiar()">
            {{ copiado() ? 'Copiado' : 'Copiar código' }}
          </button>
        }
      </div>
    </article>
  `,
  styles: `
    .cupon { position: relative; display: grid; grid-template-columns: 120px 1fr; border-radius: var(--radio-tarjeta);
      background: var(--color-tarjeta); border: 1px solid var(--color-borde); overflow: hidden; }
    .talon { display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 2px;
      padding: var(--espacio-4) var(--espacio-2); background: var(--color-navegacion); color: var(--color-texto-sobre-navy);
      border-right: 2px dashed rgba(255, 255, 255, 0.35); }
    .porcentaje { font: 600 30px/1 var(--fuente-titulos); color: var(--color-dorado); }
    .leyenda { font-size: var(--texto-auxiliar); color: var(--color-texto-sobre-navy-suave); }
    /* Muescas de la perforación */
    .cupon::before, .cupon::after { content: ''; position: absolute; left: 111px; width: 18px; height: 18px; border-radius: 50%;
      background: var(--color-fondo); border: 1px solid var(--color-borde); }
    .cupon::before { top: -10px; }
    .cupon::after { bottom: -10px; }
    .cuerpo { padding: var(--espacio-4) var(--espacio-5); display: flex; flex-direction: column; gap: var(--espacio-1); min-width: 0; }
    .promocion { font-weight: 600; color: var(--color-texto); }
    .codigo { font: 600 26px/1.2 var(--fuente-titulos); letter-spacing: 0.08em; color: var(--color-texto);
      font-variant-numeric: tabular-nums; margin: var(--espacio-1) 0; overflow-wrap: anywhere; }
    .alcance { font-size: var(--texto-auxiliar); font-weight: 600; color: var(--color-texto); }
    .detalle { font-size: var(--texto-auxiliar); color: var(--color-texto-secundario); }
    .copiar { align-self: flex-start; margin-top: var(--espacio-2); }
    .apagado .talon { background: var(--color-texto-secundario); }
    .apagado .porcentaje { color: #fff; }
    .apagado .codigo { color: var(--color-texto-secundario); text-decoration: line-through; text-decoration-thickness: 1px; }
    @media (max-width: 480px) {
      .cupon { grid-template-columns: 88px 1fr; }
      .cupon::before, .cupon::after { left: 79px; }
      .porcentaje { font-size: 24px; }
      .codigo { font-size: 21px; }
      .cuerpo { padding: var(--espacio-3) var(--espacio-4); }
    }
  `,
})
export class CuponCanje {
  readonly codigo = input.required<string>();
  readonly descuento = input.required<number>();
  readonly promocion = input.required<string>();
  readonly vence = input.required<string>();
  readonly estado = input<EstadoCodigo>('Disponible');
  readonly fechaUso = input<string | null>(null);
  readonly aplicaA = input<AplicaA>('Todos');
  readonly tope = input<number | null>(null);
  /** Dónde se aplica y hasta cuánto: lo que la caja necesita saber. */
  readonly alcance = computed(() => textoAlcance(this.aplicaA(), this.tope()));
  readonly copiado = signal(false);
  readonly disponible = computed(() => this.estado() === 'Disponible');

  copiar(): void {
    navigator.clipboard?.writeText(this.codigo()).then(
      () => {
        this.copiado.set(true);
        setTimeout(() => this.copiado.set(false), 2000);
      },
      () => undefined,
    );
  }
}
