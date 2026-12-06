import { DecimalPipe } from '@angular/common';
import { Component, OnInit, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { mensajeDeError } from '../../../servicios/errores';
import { TarjetaDato } from '../../../compartido/componentes/tarjeta-dato';
import { TablaCasos } from '../componentes/tabla-casos';
import { ResumenServicio as Resumen, ServicioClienteServicio } from '../servicio-cliente.servicio';

@Component({
  selector: 'app-resumen-servicio',
  imports: [RouterLink, TarjetaDato, TablaCasos, DecimalPipe],
  template: `
    <div class="pagina-cabecera">
      <div>
        <h1>Servicio al Cliente</h1>
        <p>Acompañamos cada experiencia con atención cercana y oportuna.</p>
      </div>
      <a routerLink="/servicio-cliente/casos/nuevo" class="btn btn-primario">Crear caso</a>
    </div>

    @if (error()) {
      <p class="alerta alerta-error" role="alert">{{ error() }}</p>
    }

    @if (resumen(); as r) {
      <div class="rejilla-datos">
        <app-tarjeta-dato etiqueta="Casos abiertos" [valor]="r.casos_abiertos" detalle="Pendientes y en proceso" />
        <app-tarjeta-dato etiqueta="Resueltos este mes" [valor]="r.resueltos_mes" detalle="Casos cerrados con solución" />
        <app-tarjeta-dato
          etiqueta="Tiempo promedio de resolución"
          [valor]="r.horas_promedio === null ? 'Sin datos' : (r.horas_promedio | number: '1.0-1') + ' h'"
          detalle="Desde el registro hasta el cierre, este mes"
        />
      </div>

      <section class="tarjeta" aria-labelledby="t-recientes">
        <div class="tarjeta-cabecera">
          <h2 id="t-recientes">Casos recientes</h2>
          <a routerLink="/servicio-cliente/casos">Ver todos</a>
        </div>
        @if (r.recientes.length > 0) {
          <app-tabla-casos [casos]="r.recientes" />
        } @else {
          <p class="vacio">No hay casos registrados todavía.</p>
        }
      </section>
    } @else if (!error()) {
      <p class="texto-secundario" role="status">Cargando el resumen…</p>
    }
  `,
})
export class ResumenServicio implements OnInit {
  private readonly servicio = inject(ServicioClienteServicio);
  readonly resumen = signal<Resumen | null>(null);
  readonly error = signal<string | null>(null);

  ngOnInit(): void {
    this.servicio.resumen().subscribe({
      next: (r) => this.resumen.set(r),
      error: (e) => this.error.set(mensajeDeError(e, 'No se pudo cargar el resumen.')),
    });
  }
}
