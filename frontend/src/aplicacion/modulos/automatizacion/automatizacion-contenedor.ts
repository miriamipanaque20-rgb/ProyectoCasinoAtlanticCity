import { Component, computed, inject } from '@angular/core';
import { Router, RouterOutlet } from '@angular/router';
import { SesionServicio } from '../../sesion/sesion.servicio';
import { MENU_ADMINISTRADOR, MENU_AUTOMATIZACION } from '../../compartido/plantilla/menus';
import { PlantillaPortal } from '../../compartido/plantilla/plantilla-portal';
import { migaRutaActual } from '../../compartido/plantilla/titulo-ruta';

/** Automatización por archivos: Operaciones, TI y el Administrador. */
@Component({
  selector: 'app-automatizacion-contenedor',
  imports: [PlantillaPortal, RouterOutlet],
  template: `
    <app-plantilla-portal
      seccion="Mi gerencia"
      [menu]="menu()"
      [usuarioNombre]="usuario()?.nombre ?? ''"
      [usuarioDetalle]="detalle()"
      [ubicacion]="['Automatización', miga()]"
      (salir)="salir()"
    >
      <router-outlet />
    </app-plantilla-portal>
  `,
})
export class AutomatizacionContenedor {
  private readonly sesion = inject(SesionServicio);
  private readonly router = inject(Router);
  readonly miga = migaRutaActual();
  readonly usuario = this.sesion.usuario;
  readonly menu = computed(() => (this.usuario()?.rol === 'Administrador' ? MENU_ADMINISTRADOR : MENU_AUTOMATIZACION));
  readonly detalle = computed(() => {
    const u = this.usuario();
    return u?.rol === 'Administrador' ? 'Administrador del sistema' : `Gerencia · ${u?.gerencia ?? ''}`;
  });

  salir(): void {
    this.sesion.cerrar();
    this.router.navigateByUrl('/ingreso');
  }
}
