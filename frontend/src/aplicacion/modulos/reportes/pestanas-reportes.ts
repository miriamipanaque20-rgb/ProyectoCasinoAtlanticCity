import { Component } from '@angular/core';
import { RouterLink, RouterLinkActive } from '@angular/router';

/** Pestañas para pasar de un reporte a otro; el menú lateral tiene una sola entrada "Reportes". */
@Component({
  selector: 'app-pestanas-reportes',
  imports: [RouterLink, RouterLinkActive],
  template: `
    <nav class="pestanas" aria-label="Reportes">
      <a routerLink="/reportes/clientes-activos" routerLinkActive="activa" ariaCurrentWhenActive="page">Clientes más activos</a>
      <a routerLink="/reportes/promociones" routerLinkActive="activa" ariaCurrentWhenActive="page">Promociones</a>
    </nav>
  `,
  styles: `
    .pestanas { display: flex; gap: var(--espacio-1); border-bottom: 1px solid var(--color-borde); margin-bottom: var(--espacio-5); }
    a { padding: var(--espacio-2) var(--espacio-3); color: var(--color-texto-secundario); font-weight: 500;
      border-bottom: 2px solid transparent; margin-bottom: -1px; text-decoration: none; }
    a:hover { color: var(--color-texto); }
    a.activa { color: var(--color-accion); border-bottom-color: var(--color-accion); }
  `,
})
export class PestanasReportes {}
