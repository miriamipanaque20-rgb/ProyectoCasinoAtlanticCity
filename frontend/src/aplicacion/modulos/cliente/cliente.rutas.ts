import { Routes } from '@angular/router';
import { ClienteContenedor } from './cliente-contenedor';

export const RUTAS_CLIENTE: Routes = [
  {
    path: '',
    component: ClienteContenedor,
    children: [
      { path: '', pathMatch: 'full', redirectTo: 'inicio' },
      {
        path: 'inicio',
        loadComponent: () => import('./paginas/inicio').then((m) => m.InicioCliente),
        title: 'Inicio · Atlantic City',
        data: { miga: 'Inicio' },
      },
      {
        path: 'promociones',
        loadComponent: () => import('./paginas/promociones').then((m) => m.PromocionesCliente),
        title: 'Mis promociones · Atlantic City',
        data: { miga: 'Mis promociones' },
      },
      {
        path: 'codigos',
        loadComponent: () => import('./paginas/codigos').then((m) => m.MisCodigos),
        title: 'Mis códigos · Atlantic City',
        data: { miga: 'Mis códigos' },
      },
      {
        path: 'datos',
        loadComponent: () => import('./paginas/mis-datos').then((m) => m.MisDatos),
        title: 'Mis datos · Atlantic City',
        data: { miga: 'Mis datos' },
      },
      {
        path: 'historial',
        loadComponent: () => import('./paginas/historial').then((m) => m.HistorialPuntos),
        title: 'Historial de puntos · Atlantic City',
        data: { miga: 'Historial de puntos' },
      },
      {
        path: 'soporte',
        loadComponent: () => import('./paginas/soporte').then((m) => m.Soporte),
        title: 'Soporte · Atlantic City',
        data: { miga: 'Soporte' },
      },
      {
        path: 'soporte/:id',
        loadComponent: () => import('./paginas/detalle-caso').then((m) => m.DetalleCasoCliente),
        title: 'Detalle del caso · Atlantic City',
        data: { miga: 'Detalle del caso' },
      },
    ],
  },
];
