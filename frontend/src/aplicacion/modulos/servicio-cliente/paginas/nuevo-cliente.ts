import { Component, inject, signal } from '@angular/core';
import { NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { Router, RouterLink } from '@angular/router';
import { erroresPorCampo, mensajeDeError } from '../../../servicios/errores';
import { ServicioClienteServicio } from '../servicio-cliente.servicio';

const PASSWORD = /^(?=.*[A-Za-z])(?=.*\d).{8,}$/;

@Component({
  selector: 'app-nuevo-cliente',
  imports: [ReactiveFormsModule, RouterLink],
  template: `
    <a routerLink="/servicio-cliente/clientes" class="volver">Volver a clientes</a>
    <div class="pagina-cabecera">
      <div>
        <h1>Registrar cliente</h1>
        <p>El cliente recibe 100 puntos de bienvenida y empieza en el nivel Bronce.</p>
      </div>
    </div>

    <form class="tarjeta formulario" [formGroup]="form" (ngSubmit)="registrar()" novalidate>
      @if (error()) {
        <p class="alerta alerta-error" role="alert">{{ error() }}</p>
      }
      <div class="fila">
        <div class="campo">
          <label for="dni">DNI</label>
          <input id="dni" formControlName="dni" maxlength="15" [attr.aria-invalid]="invalido('dni')" />
          @if (invalido('dni')) {
            <span class="error-campo">{{ errores()['dni'] ?? 'El DNI debe tener entre 8 y 15 letras o números.' }}</span>
          }
        </div>
        <div class="campo">
          <label for="telefono">Teléfono</label>
          <input id="telefono" type="tel" formControlName="telefono" maxlength="20" [attr.aria-invalid]="invalido('telefono')" />
          @if (invalido('telefono')) {
            <span class="error-campo">{{ errores()['telefono'] ?? 'Escribe un teléfono de 6 a 20 dígitos.' }}</span>
          }
        </div>
        <div class="campo">
          <label for="nombres">Nombres</label>
          <input id="nombres" formControlName="nombres" maxlength="80" [attr.aria-invalid]="invalido('nombres')" />
          @if (invalido('nombres')) {
            <span class="error-campo">Escribe los nombres.</span>
          }
        </div>
        <div class="campo">
          <label for="apellidos">Apellidos</label>
          <input id="apellidos" formControlName="apellidos" maxlength="100" [attr.aria-invalid]="invalido('apellidos')" />
          @if (invalido('apellidos')) {
            <span class="error-campo">Escribe los apellidos.</span>
          }
        </div>
        <div class="campo">
          <label for="correo">Correo electrónico</label>
          <input id="correo" type="email" formControlName="correo" maxlength="100" [attr.aria-invalid]="invalido('correo')" />
          @if (invalido('correo')) {
            <span class="error-campo">{{ errores()['correo'] ?? 'Escribe un correo válido.' }}</span>
          }
        </div>
        <div class="campo">
          <label for="password">Contraseña inicial</label>
          <input id="password" type="password" formControlName="password" autocomplete="new-password"
            aria-describedby="password-ayuda" [attr.aria-invalid]="invalido('password')" />
          <span class="ayuda" id="password-ayuda">Al menos 8 caracteres, con letras y números. Entrégala al cliente.</span>
          @if (invalido('password')) {
            <span class="error-campo">{{ errores()['password'] ?? 'La contraseña no cumple la regla.' }}</span>
          }
        </div>
        <div class="campo">
          <label for="referente">DNI del cliente que lo refirió (opcional)</label>
          <input id="referente" formControlName="dni_referente" maxlength="15" />
          <span class="ayuda">Ese cliente recibirá 200 puntos cuando este cliente haga su primera visita.</span>
        </div>
      </div>
      <div class="campo consentimiento">
        <label class="casilla">
          <input type="checkbox" formControlName="consentimiento" [attr.aria-invalid]="invalido('consentimiento')" />
          <span>El cliente leyó y aceptó el tratamiento de sus datos personales para el programa de beneficios
            (Ley N.° 29733).</span>
        </label>
        @if (invalido('consentimiento')) {
          <span class="error-campo">{{ errores()['consentimiento'] ?? 'Sin el consentimiento del cliente no se puede registrar.' }}</span>
        }
      </div>
      <button type="submit" class="btn btn-primario" [disabled]="enviando()">
        {{ enviando() ? 'Registrando…' : 'Registrar cliente' }}
      </button>
    </form>
  `,
  styles: `
    .volver { display: inline-block; margin-bottom: var(--espacio-4); }
    .formulario { max-width: 760px; }
    .fila { display: grid; grid-template-columns: 1fr 1fr; gap: 0 var(--espacio-4); }
    .casilla { display: flex; gap: var(--espacio-2); align-items: flex-start; font-weight: 400; cursor: pointer; }
    .casilla input { margin-top: 3px; width: 18px; height: 18px; flex-shrink: 0; }
    @media (max-width: 600px) { .fila { grid-template-columns: 1fr; } }
  `,
})
export class NuevoCliente {
  private readonly servicio = inject(ServicioClienteServicio);
  private readonly router = inject(Router);
  private readonly fb = inject(NonNullableFormBuilder);
  readonly enviando = signal(false);
  readonly error = signal<string | null>(null);
  readonly errores = signal<Record<string, string>>({});

  readonly form = this.fb.group({
    dni: ['', [Validators.required, Validators.pattern(/^[A-Za-z0-9]{8,15}$/)]],
    nombres: ['', Validators.required],
    apellidos: ['', Validators.required],
    telefono: ['', [Validators.required, Validators.pattern(/^\+?[0-9 ]{6,20}$/)]],
    correo: ['', [Validators.required, Validators.email]],
    password: ['', [Validators.required, Validators.pattern(PASSWORD)]],
    dni_referente: [''],
    consentimiento: [false, Validators.requiredTrue],
  });

  invalido(campo: keyof typeof this.form.controls): boolean {
    const c = this.form.controls[campo];
    return (c.invalid && c.touched) || !!this.errores()[campo];
  }

  registrar(): void {
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      return;
    }
    const datos = this.form.getRawValue();
    this.enviando.set(true);
    this.error.set(null);
    this.errores.set({});
    this.servicio.registrarCliente({ ...datos, dni_referente: datos.dni_referente.trim() || null }).subscribe({
      next: (c) => this.router.navigate(['/servicio-cliente/clientes', c.id_cliente], { queryParams: { registrado: 1 } }),
      error: (e) => {
        this.enviando.set(false);
        this.errores.set(erroresPorCampo(e));
        this.error.set(mensajeDeError(e, 'No se pudo registrar al cliente.'));
      },
    });
  }
}
