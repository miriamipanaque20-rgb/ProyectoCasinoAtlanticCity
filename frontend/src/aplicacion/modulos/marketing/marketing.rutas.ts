import { Routes } from '@angular/router';
import { MarketingContenedor } from './marketing-contenedor';

export const RUTAS_MARKETING: Routes = [
  {
    path: '',
    component: MarketingContenedor,
    children: [
      { path: '', pathMatch: 'full', redirectTo: 'resumen' },
      {
        path: 'resumen',
        loadComponent: () => import('./paginas/resumen').then((m) => m.ResumenMarketing),
        title: 'Marketing · Atlantic City',
        data: { miga: 'Resumen' },
      },
      {
        path: 'segmentos',
        loadComponent: () => import('./paginas/segmentos').then((m) => m.SegmentosMarketing),
        title: 'Segmentos · Atlantic City',
        data: { miga: 'Segmentos' },
      },
      {
        path: 'promociones',
        loadComponent: () => import('./paginas/promociones').then((m) => m.PromocionesMarketing),
        title: 'Promociones · Atlantic City',
        data: { miga: 'Promociones' },
      },
      {
        path: 'promociones/nueva',
        loadComponent: () => import('./paginas/promocion').then((m) => m.PromocionMarketing),
        title: 'Crear promoción · Atlantic City',
        data: { miga: 'Crear promoción' },
      },
      {
        path: 'promociones/:id',
        loadComponent: () => import('./paginas/promocion').then((m) => m.PromocionMarketing),
        title: 'Promoción · Atlantic City',
        data: { miga: 'Promoción' },
      },
    ],
  },
];
