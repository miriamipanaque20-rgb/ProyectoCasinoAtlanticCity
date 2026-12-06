import { DatePipe, DecimalPipe } from '@angular/common';
import { Component, OnInit, computed, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { mensajeDeError } from '../../../servicios/errores';
import { ETIQUETA_MOVIMIENTO, Inicio } from '../../../modelos/portal';
import { TarjetaDato } from '../../../compartido/componentes/tarjeta-dato';
import { TarjetaPromocion } from '../componentes/tarjeta-promocion';
import { PortalClienteServicio } from '../portal-cliente.servicio';

@Component({
  selector: 'app-inicio-cliente',
  imports: [RouterLink, DatePipe, DecimalPipe, TarjetaDato, TarjetaPromocion],
  templateUrl: './inicio.html',
  styleUrl: './inicio.scss',
})
export class InicioCliente implements OnInit {
  private readonly portal = inject(PortalClienteServicio);
  readonly datos = signal<Inicio | null>(null);
  readonly error = signal<string | null>(null);
  readonly etiquetaMovimiento = ETIQUETA_MOVIMIENTO;

  readonly ultimo = computed(() => this.datos()?.ultimos_movimientos[0] ?? null);
  readonly promocionesVisibles = computed(() => this.datos()?.promociones.slice(0, 6) ?? []);

  ngOnInit(): void {
    this.portal.inicio().subscribe({
      next: (d) => this.datos.set(d),
      error: (e) => this.error.set(mensajeDeError(e, 'No se pudo cargar tu información.')),
    });
  }
}
