import { Component, computed, input } from '@angular/core';

type Tono = 'exito' | 'info' | 'alerta' | 'error' | 'neutro';

const TONOS: Record<string, Tono> = {
  Resuelta: 'exito',
  Activa: 'exito',
  Activo: 'exito',
  Finalizada: 'neutro',
  Completado: 'exito',
  'En proceso': 'info',
  Aprobada: 'info',
  Borrador: 'alerta',
  Pendiente: 'alerta',
  Inactivo: 'error',
  Agotada: 'error',
  Anulado: 'error',
  Suspendida: 'alerta',
};

/** Insignia de estado con los colores del sistema de diseño. */
@Component({
  selector: 'app-insignia-estado',
  template: `<span class="insignia" [class]="'insignia tono-' + tono()">{{ texto() || estado() }}</span>`,
  styles: `
    .insignia {
      display: inline-block;
      padding: 3px 10px;
      border-radius: 999px;
      font-size: var(--texto-auxiliar);
      font-weight: 500;
      white-space: nowrap;
    }
    .tono-exito { background: var(--estado-exito-fondo); color: var(--estado-exito-texto); }
    .tono-info { background: var(--estado-info-fondo); color: var(--estado-info-texto); }
    .tono-alerta { background: var(--estado-alerta-fondo); color: var(--estado-alerta-texto); }
    .tono-error { background: var(--estado-error-fondo); color: var(--estado-error-texto); }
    .tono-neutro { background: var(--color-fondo); color: var(--color-texto-secundario); }
  `,
})
export class InsigniaEstado {
  readonly estado = input.required<string>();
  /** Texto a mostrar si debe ser distinto del estado. */
  readonly texto = input<string>();
  readonly tono = computed<Tono>(() => TONOS[this.estado()] ?? 'neutro');
}
