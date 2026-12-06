import { Routes } from '@angular/router';
import { ServicioClienteContenedor } from './servicio-cliente-contenedor';

export const RUTAS_SERVICIO_CLIENTE: Routes = [
  {
    path: '',
    component: ServicioClienteContenedor,
    children: [
      { path: '', pathMatch: 'full', redirectTo: 'resumen' },
      {
        path: 'resumen',
        loadComponent: () => import('./paginas/resumen').then((m) => m.ResumenServicio),
        title: 'Servicio al Cliente · Atlantic City',
        data: { miga: 'Resumen' },
      },
      {
        path: 'casos',
        loadComponent: () => import('./paginas/casos').then((m) => m.BandejaCasos),
        title: 'Casos · Atlantic City',
        data: { miga: 'Casos' },
      },
      {
        path: 'casos/nuevo',
        loadComponent: () => import('./paginas/nuevo-caso').then((m) => m.NuevoCasoServicio),
        title: 'Crear caso · Atlantic City',
        data: { miga: 'Crear caso' },
      },
      {
        path: 'casos/:id',
        loadComponent: () => import('./paginas/detalle-caso').then((m) => m.DetalleCasoServicio),
        title: 'Detalle del caso · Atlantic City',
        data: { miga: 'Detalle del caso' },
      },
      {
        path: 'clientes',
        loadComponent: () => import('./paginas/clientes').then((m) => m.ListaClientes),
        title: 'Clientes · Atlantic City',
        data: { miga: 'Clientes' },
      },
      {
        path: 'clientes/nuevo',
        loadComponent: () => import('./paginas/nuevo-cliente').then((m) => m.NuevoCliente),
        title: 'Registrar cliente · Atlantic City',
        data: { miga: 'Registrar cliente' },
      },
      {
        path: 'clientes/:id',
        loadComponent: () => import('./paginas/perfil-cliente').then((m) => m.PerfilCliente),
        title: 'Perfil del cliente · Atlantic City',
        data: { miga: 'Perfil del cliente' },
      },
    ],
  },
];
