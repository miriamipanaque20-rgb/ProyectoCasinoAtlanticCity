import { DatePipe, DecimalPipe } from '@angular/common';
import { Component, OnInit, computed, inject, signal } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import { FormsModule } from '@angular/forms';
import { CatalogosServicio } from '../../../servicios/catalogos';
import { mensajeDeError } from '../../../servicios/errores';
import { ClienteSegmento, Segmentos } from '../../../modelos/marketing';
import { Pagina } from '../../../modelos/portal';
import { SesionServicio } from '../../../sesion/sesion.servicio';
import { Paginador } from '../../../compartido/componentes/paginador';
import { MarketingServicio } from '../marketing.servicio';

@Component({
  selector: 'app-segmentos-marketing',
  imports: [FormsModule, Paginador, DatePipe, DecimalPipe],
  templateUrl: './segmentos.html',
  styleUrl: './segmentos.scss',
})
export class SegmentosMarketing implements OnInit {
  private readonly servicio = inject(MarketingServicio);
  private readonly sesion = inject(SesionServicio);
  readonly juegos = toSignal(inject(CatalogosServicio).juegos(), { initialValue: [] });
  readonly esAdmin = computed(() => this.sesion.usuario()?.rol === 'Administrador');

  readonly datos = signal<Segmentos | null>(null);
  readonly totalClientes = computed(() => this.datos()?.segmentos.reduce((t, s) => t + s.clientes, 0) ?? 0);
  readonly clientes = signal<Pagina<ClienteSegmento> | null>(null);
  readonly error = signal<string | null>(null);
  readonly aviso = signal<string | null>(null);
  readonly recalculando = signal(false);
  idSegmento: number | null = null;
  idJuego: number | null = null;

  ngOnInit(): void {
    this.cargarSegmentos();
    this.cargarClientes(1);
  }

  cargarSegmentos(): void {
    this.servicio.segmentos().subscribe({
      next: (d) => this.datos.set(d),
      error: (e) => this.error.set(mensajeDeError(e, 'No se pudieron cargar los segmentos.')),
    });
  }

  elegirSegmento(id: number | null): void {
    this.idSegmento = id;
    this.cargarClientes(1);
  }

  cargarClientes(pagina: number): void {
    this.servicio.clientes(this.idSegmento, this.idJuego, pagina).subscribe({
      next: (c) => this.clientes.set(c),
      error: (e) => this.error.set(mensajeDeError(e, 'No se pudieron cargar los clientes.')),
    });
  }

  recalcular(): void {
    this.recalculando.set(true);
    this.aviso.set(null);
    this.error.set(null);
    this.servicio.recalcular().subscribe({
      next: (r) => {
        this.recalculando.set(false);
        this.aviso.set(
          r.cambios === 0
            ? `Segmentos al día: ningún cliente cambió de nivel (${r.clientes_evaluados} evaluados).`
            : `Segmentos recalculados: ${r.cambios} ${r.cambios === 1 ? 'cliente cambió' : 'clientes cambiaron'} de nivel.`,
        );
        this.cargarSegmentos();
        this.cargarClientes(1);
      },
      error: (e) => {
        this.recalculando.set(false);
        this.error.set(mensajeDeError(e, 'No se pudo recalcular. Intenta de nuevo.'));
      },
    });
  }
}
