import { Component, inject } from '@angular/core';
import { Router, RouterOutlet, Routes } from '@angular/router';
import { SesionServicio } from '../../sesion/sesion.servicio';
import { MENU_ADMINISTRADOR } from '../../compartido/plantilla/menus';
import { PlantillaPortal } from '../../compartido/plantilla/plantilla-portal';
import { migaRutaActual } from '../../compartido/plantilla/titulo-ruta';

/** Administración: solo el Administrador, con su menú único. */
@Component({
  selector: 'app-administracion-contenedor',
  imports: [PlantillaPortal, RouterOutlet],
  template: `
    <app-plantilla-portal
      seccion="Mi gerencia"
      [menu]="menu"
      usuarioNombre="Administrador"
      usuarioDetalle="Administrador del sistema"
      [ubicacion]="['Administración', miga()]"
      (salir)="salir()"
    >
      <router-outlet />
    </app-plantilla-portal>
  `,
})
export class AdministracionContenedor {
  private readonly sesion = inject(SesionServicio);
  private readonly router = inject(Router);
  readonly miga = migaRutaActual();
  readonly menu = MENU_ADMINISTRADOR;

  salir(): void {
    this.sesion.cerrar();
    this.router.navigateByUrl('/ingreso');
  }
}

export const RUTAS_ADMINISTRACION: Routes = [
  {
    path: '',
    component: AdministracionContenedor,
    children: [
      { path: '', pathMatch: 'full', redirectTo: 'empleados' },
      {
        path: 'empleados',
        loadComponent: () => import('./paginas/empleados').then((m) => m.EmpleadosAdministracion),
        title: 'Empleados · Atlantic City',
        data: { miga: 'Empleados' },
      },
      {
        path: 'auditoria',
        loadComponent: () => import('./paginas/auditoria').then((m) => m.AuditoriaAdministracion),
        title: 'Auditoría · Atlantic City',
        data: { miga: 'Auditoría' },
      },
    ],
  },
];
