import { DecimalPipe } from '@angular/common';
import { Component, OnInit, computed, inject, signal } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import { FormsModule } from '@angular/forms';
import { CatalogosServicio } from '../../../servicios/catalogos';
import { mensajeDeError } from '../../../servicios/errores';
import { ClienteActivo, FiltrosReporte } from '../../../modelos/reportes-e-importacion';
import { Pagina } from '../../../modelos/portal';
import { SesionServicio } from '../../../sesion/sesion.servicio';
import { Paginador } from '../../../compartido/componentes/paginador';
import { PestanasReportes } from '../pestanas-reportes';
import { SEGMENTOS, errorDePeriodo, periodoPorDefecto, textoFecha } from '../periodo';
import { ReportesServicio } from '../reportes.servicio';

/** Reporte de clientes más activos (RF05) con filtros de fechas, nivel y juego. */
@Component({
  selector: 'app-clientes-activos',
  imports: [FormsModule, Paginador, DecimalPipe, PestanasReportes],
  templateUrl: './clientes-activos.html',
  styleUrl: './clientes-activos.scss',
})
export class ClientesActivos implements OnInit {
  private readonly servicio = inject(ReportesServicio);
  private readonly sesion = inject(SesionServicio);
  readonly juegos = toSignal(inject(CatalogosServicio).juegos(), { initialValue: [] });
  readonly segmentos = SEGMENTOS;
  readonly esAdmin = computed(() => this.sesion.usuario()?.rol === 'Administrador');
  readonly hoy = periodoPorDefecto().hasta;

  /** Filtros del formulario (se aplican al pulsar "Ver reporte"). */
  filtros: FiltrosReporte = { ...periodoPorDefecto(), id_segmento: null, id_juego: null };
  private aplicados: FiltrosReporte = { ...this.filtros };

  readonly resultado = signal<Pagina<ClienteActivo> | null>(null);
  readonly cargando = signal(false);
  readonly error = signal<string | null>(null);
  readonly errorPeriodo = signal<string | null>(null);
  readonly periodo = signal('');
  readonly descargando = signal(false);
  readonly errorDescarga = signal<string | null>(null);

  ngOnInit(): void {
    this.aplicar();
  }

  aplicar(): void {
    const error = errorDePeriodo(this.filtros.desde, this.filtros.hasta);
    this.errorPeriodo.set(error);
    if (error) return;
    this.aplicados = { ...this.filtros };
    this.cargar(1);
  }

  cargar(pagina: number): void {
    this.cargando.set(true);
    this.error.set(null);
    this.servicio.clientesActivos(this.aplicados, pagina).subscribe({
      next: (r) => {
        this.cargando.set(false);
        this.resultado.set(r);
        this.periodo.set(this.textoPeriodo(this.aplicados));
      },
      error: (e) => {
        this.cargando.set(false);
        this.error.set(mensajeDeError(e, 'No se pudo cargar el reporte.'));
      },
    });
  }

  /** Descarga en CSV el reporte que se ve en pantalla (los filtros aplicados). */
  descargar(): void {
    this.descargando.set(true);
    this.errorDescarga.set(null);
    this.servicio.descargarClientesActivos(this.aplicados).subscribe({
      next: () => this.descargando.set(false),
      error: (e) => {
        this.descargando.set(false);
        this.errorDescarga.set(mensajeDeError(e, 'No se pudo descargar el reporte.'));
      },
    });
  }

  private textoPeriodo(f: FiltrosReporte): string {
    const partes = [`Del ${textoFecha(f.desde)} al ${textoFecha(f.hasta)}`];
    const nivel = SEGMENTOS.find((s) => s.id === f.id_segmento)?.nombre;
    if (nivel) partes.push(`nivel ${nivel}`);
    const juego = this.juegos().find((j) => j.id_juego === f.id_juego)?.nombre;
    if (juego) partes.push(`solo ${juego}`);
    return partes.join(', ');
  }
}
