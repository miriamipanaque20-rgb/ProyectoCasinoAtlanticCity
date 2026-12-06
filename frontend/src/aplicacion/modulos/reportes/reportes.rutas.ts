import { Routes } from '@angular/router';
import { ReportesContenedor } from './reportes-contenedor';

export const RUTAS_REPORTES: Routes = [
  {
    path: '',
    component: ReportesContenedor,
    children: [
      { path: '', pathMatch: 'full', redirectTo: 'clientes-activos' },
      {
        path: 'clientes-activos',
        loadComponent: () => import('./paginas/clientes-activos').then((m) => m.ClientesActivos),
        title: 'Clientes más activos · Atlantic City',
        data: { miga: 'Clientes más activos' },
      },
      {
        path: 'promociones',
        loadComponent: () => import('./paginas/promociones').then((m) => m.PromocionesReporte),
        title: 'Desempeño de promociones · Atlantic City',
        data: { miga: 'Promociones' },
      },
    ],
  },
];
