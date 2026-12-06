import { DatePipe, DecimalPipe } from '@angular/common';
import { Component, OnInit, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { mensajeDeError } from '../../../servicios/errores';
import { FiltrosReportePromociones, PromocionReporte } from '../../../modelos/reportes-e-importacion';
import { Pagina } from '../../../modelos/portal';
import { InsigniaEstado } from '../../../compartido/componentes/insignia-estado';
import { Paginador } from '../../../compartido/componentes/paginador';
import { PestanasReportes } from '../pestanas-reportes';
import { SEGMENTOS, errorDePeriodo, periodoPorDefecto, textoFecha } from '../periodo';
import { ReportesServicio } from '../reportes.servicio';

const ESTADOS = ['Activa', 'Aprobada', 'Agotada', 'Finalizada', 'Borrador'];

/** Desempeño de promociones (RF05): canjes y puntos del periodo y uso de cupos. */
@Component({
  selector: 'app-promociones-reporte',
  imports: [FormsModule, Paginador, DecimalPipe, DatePipe, InsigniaEstado, PestanasReportes],
  templateUrl: './promociones.html',
  styleUrl: './promociones.scss',
})
export class PromocionesReporte implements OnInit {
  private readonly servicio = inject(ReportesServicio);
  readonly segmentos = SEGMENTOS;
  readonly estados = ESTADOS;
  readonly hoy = periodoPorDefecto().hasta;

  filtros: FiltrosReportePromociones = { ...periodoPorDefecto(), estado: null, id_segmento: null };
  private aplicados: FiltrosReportePromociones = { ...this.filtros };

  readonly resultado = signal<Pagina<PromocionReporte> | null>(null);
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
    this.servicio.promociones(this.aplicados, pagina).subscribe({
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

  /** Ancho de la barra de uso de cupos (0 a 100). */
  uso(p: PromocionReporte): number {
    return Math.min(100, Math.max(0, Number(p.porcentaje_uso)));
  }

  /** Descarga en CSV el reporte que se ve en pantalla (los filtros aplicados). */
  descargar(): void {
    this.descargando.set(true);
    this.errorDescarga.set(null);
    this.servicio.descargarPromociones(this.aplicados).subscribe({
      next: () => this.descargando.set(false),
      error: (e) => {
        this.descargando.set(false);
        this.errorDescarga.set(mensajeDeError(e, 'No se pudo descargar el reporte.'));
      },
    });
  }

  private textoPeriodo(f: FiltrosReportePromociones): string {
    const partes = [`Canjes del ${textoFecha(f.desde)} al ${textoFecha(f.hasta)}`];
    if (f.estado) partes.push(`estado ${f.estado}`);
    const nivel = SEGMENTOS.find((s) => s.id === f.id_segmento)?.nombre;
    if (nivel) partes.push(`nivel ${nivel}`);
    return partes.join(', ');
  }
}
