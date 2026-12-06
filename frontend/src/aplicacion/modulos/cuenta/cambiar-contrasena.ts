import { Component, computed, inject, signal } from '@angular/core';
import { AbstractControl, NonNullableFormBuilder, ReactiveFormsModule, ValidationErrors, Validators } from '@angular/forms';
import { HttpClient } from '@angular/common/http';
import { Router, RouterLink } from '@angular/router';
import { mensajeDeError } from '../../servicios/errores';
import { SesionServicio } from '../../sesion/sesion.servicio';

const PASSWORD = /^(?=.*[A-Za-z])(?=.*\d).{8,}$/;

function coinciden(grupo: AbstractControl): ValidationErrors | null {
  const nueva = grupo.get('nueva')?.value;
  const confirmar = grupo.get('confirmar')?.value;
  return nueva && confirmar && nueva !== confirmar ? { noCoinciden: true } : null;
}

/**
 * Cambio de contraseña (requisito `cuentas-usuarios`). Si la contraseña fue asignada por otra persona
 * (restablecimiento o alta de empleado), el portal trae aquí al usuario y no lo deja seguir hasta cambiarla.
 */
@Component({
  selector: 'app-cambiar-contrasena',
  imports: [ReactiveFormsModule, RouterLink],
  template: `
    <main class="pagina" id="contenido">
      <section class="tarjeta panel" aria-labelledby="t-contrasena">
        <p class="marca"><span class="logo" aria-hidden="true">AC</span> Atlantic City · Portal único</p>
        <h1 id="t-contrasena">{{ obligatorio() ? 'Crea tu contraseña' : 'Cambiar contraseña' }}</h1>
        @if (obligatorio()) {
          <p class="texto-secundario">
            Tu contraseña actual fue asignada por otra persona. Para proteger tu cuenta, crea una que solo tú conozcas.
          </p>
        }
        @if (exito()) {
          <p class="alerta alerta-exito" role="status">Contraseña actualizada.</p>
          <a [routerLink]="inicio()" class="btn btn-primario">Continuar</a>
        } @else {
          @if (error()) {
            <p class="alerta alerta-error" role="alert">{{ error() }}</p>
          }
          <form [formGroup]="form" (ngSubmit)="guardar()" novalidate>
            <div class="campo">
              <label for="actual">{{ obligatorio() ? 'Contraseña temporal' : 'Contraseña actual' }}</label>
              <input id="actual" type="password" formControlName="actual" autocomplete="current-password" />
            </div>
            <div class="campo">
              <label for="nueva">Contraseña nueva</label>
              <input id="nueva" type="password" formControlName="nueva" autocomplete="new-password"
                aria-describedby="ayuda-nueva" [attr.aria-invalid]="invalido('nueva')" />
              <span id="ayuda-nueva" class="ayuda">Al menos 8 caracteres, con letras y números.</span>
              @if (invalido('nueva')) {
                <span class="error-campo">La contraseña no cumple la regla.</span>
              }
            </div>
            <div class="campo">
              <label for="confirmar">Repite la contraseña nueva</label>
              <input id="confirmar" type="password" formControlName="confirmar" autocomplete="new-password"
                [attr.aria-invalid]="form.hasError('noCoinciden') && form.controls.confirmar.touched" />
              @if (form.hasError('noCoinciden') && form.controls.confirmar.touched) {
                <span class="error-campo">Las contraseñas no coinciden.</span>
              }
            </div>
            <div class="acciones">
              <button type="submit" class="btn btn-primario" [disabled]="guardando()">
                {{ guardando() ? 'Guardando…' : 'Guardar contraseña' }}
              </button>
              @if (obligatorio()) {
                <button type="button" class="btn btn-secundario" (click)="salir()">Cerrar sesión</button>
              } @else {
                <a [routerLink]="inicio()" class="btn btn-secundario">Cancelar</a>
              }
            </div>
          </form>
        }
      </section>
    </main>
  `,
  styles: `
    .pagina { min-height: 100vh; display: grid; place-items: center; padding: var(--espacio-5) var(--espacio-4);
      background: var(--color-fondo); }
    .panel { width: min(440px, 100%); padding: var(--espacio-6) var(--espacio-5); }
    .marca { display: flex; align-items: center; gap: var(--espacio-2); font-weight: 600; color: var(--color-texto);
      margin-bottom: var(--espacio-5); }
    .logo { display: grid; place-items: center; width: 32px; height: 32px; border-radius: 8px; border: 1.5px solid var(--color-dorado);
      background: var(--color-navegacion); color: var(--color-dorado); font: 600 12px var(--fuente-titulos); }
    h1 { font-size: 24px; margin-bottom: var(--espacio-2); }
    .texto-secundario { margin-bottom: var(--espacio-4); }
    form { margin-top: var(--espacio-4); }
    .acciones { display: flex; gap: var(--espacio-2); flex-wrap: wrap; margin-top: var(--espacio-2); }
  `,
})
export class CambiarContrasena {
  private readonly http = inject(HttpClient);
  private readonly sesion = inject(SesionServicio);
  private readonly router = inject(Router);
  private readonly fb = inject(NonNullableFormBuilder);
  readonly obligatorio = computed(() => !!this.sesion.usuario()?.cambio_obligatorio);
  readonly inicio = computed(() => this.sesion.rutaInicio());
  readonly guardando = signal(false);
  readonly exito = signal(false);
  readonly error = signal<string | null>(null);

  readonly form = this.fb.group(
    {
      actual: ['', Validators.required],
      nueva: ['', [Validators.required, Validators.pattern(PASSWORD)]],
      confirmar: ['', Validators.required],
    },
    { validators: coinciden },
  );

  invalido(campo: 'nueva'): boolean {
    const c = this.form.controls[campo];
    return c.invalid && c.touched;
  }

  guardar(): void {
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      return;
    }
    const { actual, nueva } = this.form.getRawValue();
    this.guardando.set(true);
    this.error.set(null);
    this.http.post<void>('/api/v1/auth/cambiar-contrasena', { actual, nueva }).subscribe({
      next: () => {
        this.guardando.set(false);
        this.sesion.actualizarUsuario({ cambio_obligatorio: false });
        this.exito.set(true);
      },
      error: (e) => {
        this.guardando.set(false);
        this.error.set(mensajeDeError(e, 'No se pudo cambiar la contraseña.'));
      },
    });
  }

  salir(): void {
    this.sesion.cerrar();
    this.router.navigateByUrl('/ingreso');
  }
}
