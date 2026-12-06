import { Component, computed, inject } from '@angular/core';
import { Router } from '@angular/router';
import { SesionServicio } from '../../sesion/sesion.servicio';
import { OpcionMenu, PlantillaPortal } from '../../compartido/plantilla/plantilla-portal';

/**
 * Panel de las gerencias sin módulos en el portal. Solo lo usa RRHH: la capacitación
 * del personal se realiza fuera del sistema (Anexo 6.6). Las demás gerencias tienen su propia vista.
 */
@Component({
  selector: 'app-panel-gerencia',
  imports: [PlantillaPortal],
  template: `
    <app-plantilla-portal
      seccion="Mi gerencia"
      [menu]="menu"
      [usuarioNombre]="usuario()?.nombre ?? ''"
      [usuarioDetalle]="'Gerencia · ' + gerencia()"
      [ubicacion]="[gerencia()]"
      (salir)="salir()"
    >
      <div class="pagina-cabecera">
        <div>
          <h1>{{ gerencia() }}</h1>
          <p>Hola, {{ usuario()?.nombre }}.</p>
        </div>
      </div>
      <section class="tarjeta aviso" aria-labelledby="t-aviso">
        <h2 id="t-aviso">Tu acceso está listo</h2>
        <p class="texto-secundario">{{ mensaje() }}</p>
      </section>
    </app-plantilla-portal>
  `,
  styles: `
    .aviso { max-width: 640px; }
    .aviso h2 { margin-bottom: var(--espacio-2); }
  `,
})
export class PanelGerencia {
  private readonly sesion = inject(SesionServicio);
  private readonly router = inject(Router);
  readonly usuario = this.sesion.usuario;
  readonly gerencia = computed(() => this.usuario()?.gerencia ?? 'Mi gerencia');
  readonly menu: OpcionMenu[] = [{ ruta: '/gerencia', etiqueta: 'Resumen', icono: 'inicio' }];

  readonly mensaje = computed(() =>
    this.gerencia() === 'RRHH'
      ? 'Ya tienes acceso al portal. En el piloto, la capacitación del personal se realiza fuera del sistema.'
      : 'Ya tienes acceso al portal. Tu gerencia no tiene módulos en el piloto.',
  );

  salir(): void {
    this.sesion.cerrar();
    this.router.navigateByUrl('/ingreso');
  }
}
