import { DatePipe, DecimalPipe } from '@angular/common';
import { Component, computed, input, output } from '@angular/core';
import { RouterLink } from '@angular/router';
import { Promocion, textoAlcance } from '../../../modelos/portal';
import { InsigniaEstado } from '../../../compartido/componentes/insignia-estado';

/** Tarjeta de promoción del cliente. Con `canjeable`, muestra "Usar promoción" cuando el saldo alcanza. */
@Component({
  selector: 'app-tarjeta-promocion',
  imports: [InsigniaEstado, DatePipe, DecimalPipe, RouterLink],
  template: `
    <article class="tarjeta promo" [class.compacta]="compacta()" [class.usada]="promocion().ya_canjeada">
      <header>
        <span class="descuento">{{ promocion().descuento | number: '1.0-0' }}%</span>
        <app-insignia-estado [estado]="tono()" [texto]="textoEstado()" />
      </header>
      <h3>{{ promocion().nombre }}</h3>
      @if (!compacta()) {
        <p class="texto-secundario descripcion">{{ promocion().descripcion }}</p>
        <p class="alcance">{{ alcance() }}</p>
      }
      @if (promocion().juego) {
        <p class="juego">Para quienes juegan {{ promocion().juego }}</p>
      }
      <p class="texto-auxiliar">
        Hasta el {{ promocion().fecha_fin | date: "d 'de' MMMM" }} ·
        {{ promocion().puntos_requeridos | number }} pts ·
        {{ promocion().cupos_disponibles | number }} {{ promocion().cupos_disponibles === 1 ? 'cupo' : 'cupos' }}
      </p>
      @if (canjeable() && !compacta() && disponible()) {
        <button type="button" class="btn btn-primario usar" (click)="usar.emit(promocion())">Usar promoción</button>
      }
      @if (canjeable() && !compacta() && promocion().ya_canjeada) {
        <a routerLink="/cliente/codigos" class="ver-codigo">Ver código</a>
      }
    </article>
  `,
  styles: `
    .promo { display: flex; flex-direction: column; gap: var(--espacio-2); height: 100%; }
    header { display: flex; justify-content: space-between; align-items: center; gap: var(--espacio-2); }
    .descuento { font: 600 24px var(--fuente-titulos); color: var(--color-texto); }
    .compacta .descuento { font-size: 18px; }
    h3 { font-size: var(--texto-titulo-tarjeta); }
    .descripcion { flex: 1; }
    .alcance { font-size: var(--texto-auxiliar); font-weight: 600; color: var(--color-texto); }
    .juego { align-self: flex-start; font-size: var(--texto-auxiliar); padding: 2px 10px; border-radius: 999px;
      border: 1px solid var(--color-dorado); color: var(--color-texto); }
    .usar { align-self: flex-start; margin-top: var(--espacio-2); }
    .usada { background: var(--color-fondo); }
    .ver-codigo { align-self: flex-start; margin-top: var(--espacio-2); font-weight: 600; }
  `,
})
export class TarjetaPromocion {
  readonly promocion = input.required<Promocion>();
  readonly compacta = input(false);
  readonly canjeable = input(false);
  readonly usar = output<Promocion>();

  readonly alcance = computed(() => textoAlcance(this.promocion().aplica_a, this.promocion().tope_descuento));
  readonly alcanza = computed(() => this.promocion().puntos_faltantes === 0);
  readonly disponible = computed(
    () => this.alcanza() && !this.promocion().ya_canjeada && this.promocion().cupos_disponibles > 0,
  );
  readonly tono = computed(() => {
    if (this.promocion().ya_canjeada) return 'Finalizada';
    if (this.promocion().cupos_disponibles <= 0) return 'Agotada';
    return this.alcanza() ? 'Activa' : 'Pendiente';
  });
  readonly textoEstado = computed(() => {
    const p = this.promocion();
    if (p.ya_canjeada) return 'Canjeada';
    if (p.cupos_disponibles <= 0) return 'Sin cupos';
    return this.alcanza() ? 'Te alcanzan los puntos' : `Te faltan ${p.puntos_faltantes.toLocaleString('es-PE')} pts`;
  });
}
