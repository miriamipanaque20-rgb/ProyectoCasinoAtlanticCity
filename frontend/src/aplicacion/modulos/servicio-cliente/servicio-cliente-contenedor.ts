import { Component, computed, inject } from '@angular/core';
import { Router, RouterOutlet } from '@angular/router';
import { SesionServicio } from '../../sesion/sesion.servicio';
import { MENU_ADMINISTRADOR, MENU_SERVICIO_CLIENTE } from '../../compartido/plantilla/menus';
import { PlantillaPortal } from '../../compartido/plantilla/plantilla-portal';
import { migaRutaActual } from '../../compartido/plantilla/titulo-ruta';

@Component({
  selector: 'app-servicio-cliente-contenedor',
  imports: [PlantillaPortal, RouterOutlet],
  template: `
    <app-plantilla-portal
      seccion="Mi gerencia"
      [menu]="menu()"
      [usuarioNombre]="usuario()?.nombre ?? ''"
      [usuarioDetalle]="detalle()"
      [ubicacion]="['Servicio al Cliente', miga()]"
      (salir)="salir()"
    >
      <router-outlet />
    </app-plantilla-portal>
  `,
})
export class ServicioClienteContenedor {
  private readonly sesion = inject(SesionServicio);
  private readonly router = inject(Router);
  readonly miga = migaRutaActual();
  readonly usuario = this.sesion.usuario;
  readonly detalle = computed(() =>
    this.usuario()?.rol === 'Administrador' ? 'Administrador del sistema' : 'Gerencia · Servicio al Cliente',
  );
  readonly menu = computed(() => (this.usuario()?.rol === 'Administrador' ? MENU_ADMINISTRADOR : MENU_SERVICIO_CLIENTE));

  salir(): void {
    this.sesion.cerrar();
    this.router.navigateByUrl('/ingreso');
  }
}
