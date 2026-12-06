import { Component, computed, inject } from '@angular/core';
import { Router, RouterOutlet } from '@angular/router';
import { SesionServicio } from '../../sesion/sesion.servicio';
import { MENU_ADMINISTRADOR, MENU_MARKETING } from '../../compartido/plantilla/menus';
import { PlantillaPortal } from '../../compartido/plantilla/plantilla-portal';
import { migaRutaActual } from '../../compartido/plantilla/titulo-ruta';

@Component({
  selector: 'app-marketing-contenedor',
  imports: [PlantillaPortal, RouterOutlet],
  template: `
    <app-plantilla-portal
      seccion="Mi gerencia"
      [menu]="menu()"
      [usuarioNombre]="usuario()?.nombre ?? ''"
      [usuarioDetalle]="esAdmin() ? 'Administrador del sistema' : 'Gerencia · Marketing'"
      [ubicacion]="['Marketing', miga()]"
      (salir)="salir()"
    >
      <router-outlet />
    </app-plantilla-portal>
  `,
})
export class MarketingContenedor {
  private readonly sesion = inject(SesionServicio);
  private readonly router = inject(Router);
  readonly miga = migaRutaActual();
  readonly usuario = this.sesion.usuario;
  readonly esAdmin = computed(() => this.usuario()?.rol === 'Administrador');
  readonly menu = computed(() => (this.esAdmin() ? MENU_ADMINISTRADOR : MENU_MARKETING));

  salir(): void {
    this.sesion.cerrar();
    this.router.navigateByUrl('/ingreso');
  }
}
