import { Component, input } from '@angular/core';

export type NombreIcono =
  | 'inicio'
  | 'promociones'
  | 'historial'
  | 'soporte'
  | 'clientes'
  | 'casos'
  | 'segmentos'
  | 'campana'
  | 'ticket'
  | 'reportes'
  | 'archivos'
  | 'salir'
  | 'menu'
  | 'cerrar';

/** Íconos de línea (24x24) usados en el menú lateral. Decorativos: el texto los acompaña. */
@Component({
  selector: 'app-icono',
  template: `
    <svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" stroke-width="1.8"
      stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
      @switch (nombre()) {
        @case ('inicio') {
          <rect x="3" y="3" width="7" height="7" rx="1.5" /><rect x="14" y="3" width="7" height="7" rx="1.5" />
          <rect x="3" y="14" width="7" height="7" rx="1.5" /><rect x="14" y="14" width="7" height="7" rx="1.5" />
        }
        @case ('promociones') {
          <rect x="3" y="8" width="18" height="13" rx="1.5" /><path d="M12 8v13M3 12h18" />
          <path d="M12 8c-1.5-3-5-3.5-5-1.2C7 8.3 9.5 8 12 8c2.5 0 5 .3 5-1.2C17 4.5 13.5 5 12 8z" />
        }
        @case ('historial') {
          <path d="M3 12a9 9 0 1 0 3-6.7L3 8" /><path d="M3 3v5h5" /><path d="M12 7v5l3 2" />
        }
        @case ('soporte') {
          <path d="M21 12a8 8 0 0 1-11.6 7.1L4 20l1-4.6A8 8 0 1 1 21 12z" />
        }
        @case ('clientes') {
          <circle cx="9" cy="8" r="3.5" /><path d="M2.5 20c.8-3.5 3.4-5.5 6.5-5.5s5.7 2 6.5 5.5" />
          <path d="M16 4.6a3.5 3.5 0 0 1 0 6.8M18 14.8c1.8.7 3 2.5 3.5 5.2" />
        }
        @case ('casos') {
          <path d="M4 5h6l2 2h8v12H4z" /><path d="M8 13h8" />
        }
        @case ('segmentos') {
          <path d="M12 3v9h9" /><path d="M20.5 15.5A9 9 0 1 1 8.5 3.7" />
        }
        @case ('campana') {
          <path d="M6 9a6 6 0 0 1 12 0c0 5 2 6.5 2 6.5H4S6 14 6 9z" /><path d="M10 19a2 2 0 0 0 4 0" />
        }
        @case ('reportes') {
          <path d="M4 20h16" /><path d="M7 16v-5M12 16V6M17 16v-8" />
        }
        @case ('archivos') {
          <path d="M14 3H7a1.5 1.5 0 0 0-1.5 1.5v15A1.5 1.5 0 0 0 7 21h10a1.5 1.5 0 0 0 1.5-1.5V7.5z" />
          <path d="M14 3v4.5h4.5" /><path d="M12 11v6M9.5 14.5 12 17l2.5-2.5" />
        }
        @case ('ticket') {
          <path d="M3 8a2 2 0 0 0 0 4v0a2 2 0 0 0 0 4v1.5A1.5 1.5 0 0 0 4.5 19h15a1.5 1.5 0 0 0 1.5-1.5V16a2 2 0 0 1 0-4 2 2 0 0 1 0-4V6.5A1.5 1.5 0 0 0 19.5 5h-15A1.5 1.5 0 0 0 3 6.5z" />
          <path d="M15 5v14" stroke-dasharray="2 2.5" />
        }
        @case ('salir') {
          <path d="M15 4h4v16h-4" /><path d="M10 8l-4 4 4 4" /><path d="M6 12h10" />
        }
        @case ('menu') {
          <path d="M4 6h16M4 12h16M4 18h16" />
        }
        @case ('cerrar') {
          <path d="M6 6l12 12M18 6L6 18" />
        }
      }
    </svg>
  `,
  styles: `:host { display: inline-flex; }`,
})
export class Icono {
  readonly nombre = input.required<NombreIcono>();
}
