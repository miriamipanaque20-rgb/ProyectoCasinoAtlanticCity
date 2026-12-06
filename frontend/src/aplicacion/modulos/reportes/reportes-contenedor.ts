import { Component, computed, inject } from '@angular/core';
import { Router, RouterOutlet } from '@angular/router';
import { SesionServicio } from '../../sesion/sesion.servicio';
import { MENU_ADMINISTRADOR, MENU_DESARROLLO_NEGOCIOS, MENU_MARKETING } from '../../compartido/plantilla/menus';
import { PlantillaPortal } from '../../compartido/plantilla/plantilla-portal';
import { migaRutaActual } from '../../compartido/plantilla/titulo-ruta';

/** Reportes: los usan Desarrollo de Negocios, Marketing y el Administrador, cada uno con su menú. */
@Component({
  selector: 'app-reportes-contenedor',
  imports: [PlantillaPortal, RouterOutlet],
  template: `
    <app-plantilla-portal
      seccion="Mi gerencia"
      [menu]="menu()"
      [usuarioNombre]="usuario()?.nombre ?? ''"
      [usuarioDetalle]="detalle()"
      [ubicacion]="['Reportes', miga()]"
      (salir)="salir()"
    >
      <router-outlet />
    </app-plantilla-portal>
  `,
})
export class ReportesContenedor {
  private readonly sesion = inject(SesionServicio);
  private readonly router = inject(Router);
  readonly miga = migaRutaActual();
  readonly usuario = this.sesion.usuario;
  readonly menu = computed(() => {
    const u = this.usuario();
    if (u?.rol === 'Administrador') return MENU_ADMINISTRADOR;
    return u?.vista === 'marketing' ? MENU_MARKETING : MENU_DESARROLLO_NEGOCIOS;
  });
  readonly detalle = computed(() => {
    const u = this.usuario();
    return u?.rol === 'Administrador' ? 'Administrador del sistema' : `Gerencia · ${u?.gerencia ?? ''}`;
  });

  salir(): void {
    this.sesion.cerrar();
    this.router.navigateByUrl('/ingreso');
  }
}
