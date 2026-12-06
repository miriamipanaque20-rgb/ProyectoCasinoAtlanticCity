import { DatePipe } from '@angular/common';
import { Component, OnInit, computed, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { mensajeDeError } from '../../../servicios/errores';
import { ResumenMarketing as Resumen } from '../../../modelos/marketing';
import { SesionServicio } from '../../../sesion/sesion.servicio';
import { TarjetaDato } from '../../../compartido/componentes/tarjeta-dato';
import { DistribucionSegmentos } from '../componentes/distribucion-segmentos';
import { MarketingServicio } from '../marketing.servicio';

@Component({
  selector: 'app-resumen-marketing',
  imports: [RouterLink, TarjetaDato, DistribucionSegmentos, DatePipe],
  template: `
    <div class="pagina-cabecera">
      <div>
        <h1>Marketing</h1>
        <p>Promociones pensadas para cada nivel de cliente.</p>
      </div>
      <a routerLink="/marketing/promociones/nueva" class="btn btn-primario">Crear promoción</a>
    </div>

    @if (error()) {
      <p class="alerta alerta-error" role="alert">{{ error() }}</p>
    }

    @if (resumen(); as r) {
      <div class="rejilla-datos">
        <app-tarjeta-dato etiqueta="Clientes registrados" [valor]="r.clientes" detalle="Base consolidada del portal" />
        <app-tarjeta-dato etiqueta="Promociones por aprobar" [valor]="r.por_aprobar"
          [detalle]="esAdmin() ? 'Esperan tu aprobación' : 'Esperan la aprobación del Administrador'" />
        <app-tarjeta-dato etiqueta="Promociones activas" [valor]="r.activas" detalle="Visibles para los clientes" />
        <app-tarjeta-dato etiqueta="Canjes del mes" [valor]="r.canjes_mes" detalle="Promociones usadas este mes" />
      </div>

      <div class="rejilla">
        <section class="tarjeta" aria-labelledby="t-dist">
          <div class="tarjeta-cabecera">
            <h2 id="t-dist">Clientes por segmento</h2>
            <a routerLink="/marketing/segmentos">Ver segmentos</a>
          </div>
          <app-distribucion-segmentos [segmentos]="r.segmentos" />
        </section>

        <section class="tarjeta" aria-labelledby="t-seg">
          <h2 id="t-seg">Última segmentación</h2>
          @if (r.ultima_ejecucion; as u) {
            <p class="cifra">{{ u.cambios }} {{ u.cambios === 1 ? 'cambio' : 'cambios' }}</p>
            <p class="texto-secundario">
              {{ u.origen === 'Automatico' ? 'Recálculo automático' : 'Recálculo a pedido' }} del
              {{ u.fecha | date: "d 'de' MMMM, HH:mm" }} · {{ u.clientes_evaluados }} clientes evaluados
            </p>
          } @else {
            <p class="texto-secundario">Todavía no se recalcularon los segmentos.</p>
          }
          <p class="texto-auxiliar nota">El sistema recalcula los segmentos una vez al día con las visitas y el gasto de los últimos 90 días.</p>
        </section>
      </div>
    } @else if (!error()) {
      <p class="texto-secundario" role="status">Cargando el resumen…</p>
    }
  `,
  styles: `
    .rejilla { display: grid; grid-template-columns: 3fr 2fr; gap: var(--espacio-4); align-items: start; }
    h2 { margin-bottom: var(--espacio-3); }
    .tarjeta-cabecera h2 { margin-bottom: 0; }
    .nota { margin-top: var(--espacio-4); padding-top: var(--espacio-3); border-top: 1px solid var(--color-linea); }
    @media (max-width: 900px) { .rejilla { grid-template-columns: 1fr; } }
  `,
})
export class ResumenMarketing implements OnInit {
  private readonly servicio = inject(MarketingServicio);
  private readonly sesion = inject(SesionServicio);
  readonly esAdmin = computed(() => this.sesion.usuario()?.rol === 'Administrador');
  readonly resumen = signal<Resumen | null>(null);
  readonly error = signal<string | null>(null);

  ngOnInit(): void {
    this.servicio.resumen().subscribe({
      next: (r) => this.resumen.set(r),
      error: (e) => this.error.set(mensajeDeError(e, 'No se pudo cargar el resumen.')),
    });
  }
}
