import { AfterViewInit, Component, ElementRef, inject, output, signal, viewChild } from '@angular/core';
import { mensajeDeError } from '../../../servicios/errores';
import { SesionServicio } from '../../../sesion/sesion.servicio';
import { PortalClienteServicio } from '../portal-cliente.servicio';

/**
 * Aviso de tratamiento de datos personales (requisito `proteccion-datos`, Ley N.° 29733). Se muestra a un cliente
 * sin consentimiento registrado y no se puede cerrar sin aceptarlo o sin cerrar la sesión.
 */
@Component({
  selector: 'app-aviso-consentimiento',
  template: `
    <dialog #dialogo class="dialogo" aria-labelledby="t-datos" (cancel)="$event.preventDefault()">
      <h2 id="t-datos">Tus datos personales</h2>
      <p>Atlantic City usa tus datos (nombre, DNI, contacto, visitas y consumos) para administrar tu cuenta de socio,
        calcular tus puntos y tu nivel y ofrecerte promociones de acuerdo con tu actividad.</p>
      <p>Tus datos se guardan de forma segura y solo los ve el personal autorizado. Puedes pedir en cualquier momento
        el acceso, la corrección o la eliminación de tus datos desde Soporte, con la categoría «Datos personales».</p>
      <p class="texto-auxiliar">Ley N.° 29733, Ley de Protección de Datos Personales.</p>
      @if (error()) {
        <p class="alerta alerta-error" role="alert">{{ error() }}</p>
      }
      <div class="acciones">
        <button type="button" class="btn btn-primario" (click)="aceptar()" [disabled]="enviando()">
          {{ enviando() ? 'Guardando…' : 'Acepto' }}
        </button>
        <button type="button" class="btn btn-secundario" (click)="salir.emit()">Cerrar sesión</button>
      </div>
    </dialog>
  `,
  styles: `
    .dialogo { width: min(520px, calc(100vw - 32px)); border: 1px solid var(--color-borde); border-radius: var(--radio-tarjeta);
      padding: var(--espacio-5); color: var(--color-texto); box-shadow: 0 20px 48px rgba(11, 31, 75, 0.2); }
    .dialogo::backdrop { background: rgba(11, 31, 75, 0.6); }
    h2 { margin-bottom: var(--espacio-3); }
    p { margin-bottom: var(--espacio-3); }
    .acciones { display: flex; gap: var(--espacio-2); flex-wrap: wrap; margin-top: var(--espacio-4); }
  `,
})
export class AvisoConsentimiento implements AfterViewInit {
  private readonly portal = inject(PortalClienteServicio);
  private readonly sesion = inject(SesionServicio);
  private readonly dialogo = viewChild.required<ElementRef<HTMLDialogElement>>('dialogo');
  readonly salir = output<void>();
  readonly enviando = signal(false);
  readonly error = signal<string | null>(null);

  ngAfterViewInit(): void {
    const d = this.dialogo().nativeElement;
    if (typeof d.showModal === 'function' && !d.open) d.showModal();
  }

  aceptar(): void {
    this.enviando.set(true);
    this.error.set(null);
    this.portal.aceptarConsentimiento().subscribe({
      next: () => {
        this.enviando.set(false);
        this.dialogo().nativeElement.close?.();
        this.sesion.actualizarUsuario({ requiere_consentimiento: false });
      },
      error: (e) => {
        this.enviando.set(false);
        this.error.set(mensajeDeError(e, 'No se pudo guardar tu respuesta. Intenta de nuevo.'));
      },
    });
  }
}
