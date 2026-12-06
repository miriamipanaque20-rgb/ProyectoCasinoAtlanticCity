import { Routes } from '@angular/router';
import {
  requiereAdmin,
  requiereAutomatizacion,
  requiereMarketing,
  requiereReportes,
  requiereSesion,
  requiereVista,
  soloSinSesion,
} from './sesion/permisos';

export const rutas: Routes = [
  { path: '', pathMatch: 'full', redirectTo: 'ingreso' },
  {
    path: 'ingreso',
    canMatch: [soloSinSesion],
    loadComponent: () => import('./modulos/ingreso/ingreso').then((m) => m.Ingreso),
    title: 'Ingresar · Atlantic City',
  },
  {
    path: 'cliente',
    canMatch: [requiereVista('cliente')],
    loadChildren: () => import('./modulos/cliente/cliente.rutas').then((m) => m.RUTAS_CLIENTE),
  },
  {
    path: 'servicio-cliente',
    canMatch: [requiereVista('servicio-cliente')],
    loadChildren: () =>
      import('./modulos/servicio-cliente/servicio-cliente.rutas').then((m) => m.RUTAS_SERVICIO_CLIENTE),
  },
  {
    path: 'marketing',
    canMatch: [requiereMarketing],
    loadChildren: () => import('./modulos/marketing/marketing.rutas').then((m) => m.RUTAS_MARKETING),
  },
  {
    path: 'reportes',
    canMatch: [requiereReportes],
    loadChildren: () => import('./modulos/reportes/reportes.rutas').then((m) => m.RUTAS_REPORTES),
  },
  {
    path: 'automatizacion',
    canMatch: [requiereAutomatizacion],
    loadChildren: () =>
      import('./modulos/automatizacion/automatizacion.rutas').then((m) => m.RUTAS_AUTOMATIZACION),
  },
  {
    path: 'cuenta/contrasena',
    canMatch: [requiereSesion],
    loadComponent: () => import('./modulos/cuenta/cambiar-contrasena').then((m) => m.CambiarContrasena),
    title: 'Cambiar contraseña · Atlantic City',
  },
  {
    path: 'administracion',
    canMatch: [requiereAdmin],
    loadChildren: () =>
      import('./modulos/administracion/administracion.rutas').then((m) => m.RUTAS_ADMINISTRACION),
  },
  {
    path: 'gerencia',
    canMatch: [requiereVista('gerencia')],
    loadComponent: () => import('./modulos/gerencia/panel-gerencia').then((m) => m.PanelGerencia),
    title: 'Mi gerencia · Atlantic City',
  },
  { path: '**', redirectTo: 'ingreso' },
];
