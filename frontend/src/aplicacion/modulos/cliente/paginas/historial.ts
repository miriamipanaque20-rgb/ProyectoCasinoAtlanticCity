import { DatePipe, DecimalPipe } from '@angular/common';
import { Component, OnInit, inject, signal } from '@angular/core';
import { NonNullableFormBuilder, ReactiveFormsModule } from '@angular/forms';
import { mensajeDeError } from '../../../servicios/errores';
import { ETIQUETA_MOVIMIENTO, Movimiento, Pagina, TipoMovimiento } from '../../../modelos/portal';
import { Paginador } from '../../../compartido/componentes/paginador';
import { PortalClienteServicio } from '../portal-cliente.servicio';

const TAMANO = 10;

@Component({
  selector: 'app-historial-puntos',
  imports: [ReactiveFormsModule, DatePipe, DecimalPipe, Paginador],
  templateUrl: './historial.html',
  styleUrl: './historial.scss',
})
export class HistorialPuntos implements OnInit {
  private readonly portal = inject(PortalClienteServicio);
  private readonly fb = inject(NonNullableFormBuilder);

  readonly etiquetaMovimiento = ETIQUETA_MOVIMIENTO;
  readonly resultado = signal<Pagina<Movimiento> | null>(null);
  readonly saldo = signal<number | null>(null);
  readonly error = signal<string | null>(null);
  readonly cargando = signal(false);
  readonly hayFiltros = signal(false);

  readonly filtros = this.fb.group({
    desde: [''],
    hasta: [''],
    tipo: ['' as TipoMovimiento | ''],
    concepto: [''],
  });

  ngOnInit(): void {
    this.portal.inicio().subscribe({ next: (d) => this.saldo.set(d.perfil.saldo), error: () => undefined });
    this.cargar(1);
  }

  aplicar(): void {
    const { desde, hasta } = this.filtros.getRawValue();
    if (desde && hasta && desde > hasta) {
      this.error.set('La fecha inicial no puede ser posterior a la fecha final.');
      return;
    }
    this.cargar(1);
  }

  limpiar(): void {
    this.filtros.reset();
    this.cargar(1);
  }

  cargar(pagina: number): void {
    const f = this.filtros.getRawValue();
    this.hayFiltros.set(!!(f.desde || f.hasta || f.tipo || f.concepto.trim()));
    this.error.set(null);
    this.cargando.set(true);
    this.portal.movimientos({ ...f, pagina, tamano: TAMANO }).subscribe({
      next: (r) => {
        this.resultado.set(r);
        this.cargando.set(false);
      },
      error: (e) => {
        this.cargando.set(false);
        this.error.set(mensajeDeError(e, 'No se pudo cargar tu historial.'));
      },
    });
  }
}
