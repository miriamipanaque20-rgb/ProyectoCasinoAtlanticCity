import { Component, computed, inject } from '@angular/core';
import { Router, RouterOutlet } from '@angular/router';
import { SesionServicio } from '../../sesion/sesion.servicio';
import { OpcionMenu, PlantillaPortal } from '../../compartido/plantilla/plantilla-portal';
import { migaRutaActual } from '../../compartido/plantilla/titulo-ruta';
import { CampanaAvisos } from './componentes/campana-avisos';
import { AvisoConsentimiento } from './componentes/aviso-consentimiento';

@Component({
  selector: 'app-cliente-contenedor',
  imports: [PlantillaPortal, RouterOutlet, CampanaAvisos, AvisoConsentimiento],
  template: `
    <app-plantilla-portal
      seccion="Mi experiencia"
      [menu]="menu"
      [usuarioNombre]="nombre()"
      usuarioDetalle="Cliente"
      [ubicacion]="['Cliente', miga()]"
      (salir)="salir()"
    >
      <app-campana-avisos cabecera />
      <router-outlet />
    </app-plantilla-portal>
    @if (requiereConsentimiento()) {
      <app-aviso-consentimiento (salir)="salir()" />
    }
  `,
})
export class ClienteContenedor {
  private readonly sesion = inject(SesionServicio);
  private readonly router = inject(Router);
  readonly miga = migaRutaActual();
  readonly nombre = computed(() => this.sesion.usuario()?.nombre ?? '');
  readonly requiereConsentimiento = computed(() => !!this.sesion.usuario()?.requiere_consentimiento);
  readonly menu: OpcionMenu[] = [
    { ruta: '/cliente/inicio', etiqueta: 'Inicio', icono: 'inicio' },
    { ruta: '/cliente/promociones', etiqueta: 'Mis promociones', icono: 'promociones' },
    { ruta: '/cliente/codigos', etiqueta: 'Mis códigos', icono: 'ticket' },
    { ruta: '/cliente/historial', etiqueta: 'Historial', icono: 'historial' },
    { ruta: '/cliente/soporte', etiqueta: 'Soporte', icono: 'soporte' },
    { ruta: '/cliente/datos', etiqueta: 'Mis datos', icono: 'clientes' },
  ];

  salir(): void {
    this.sesion.cerrar();
    this.router.navigateByUrl('/ingreso');
  }
}
