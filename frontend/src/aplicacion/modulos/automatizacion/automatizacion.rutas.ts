import { Routes } from '@angular/router';
import { AutomatizacionContenedor } from './automatizacion-contenedor';

export const RUTAS_AUTOMATIZACION: Routes = [
  {
    path: '',
    component: AutomatizacionContenedor,
    children: [
      { path: '', pathMatch: 'full', redirectTo: 'archivos' },
      {
        path: 'archivos',
        loadComponent: () => import('./paginas/archivos').then((m) => m.ArchivosAutomatizacion),
        title: 'Archivos · Atlantic City',
        data: { miga: 'Archivos' },
      },
    ],
  },
];
