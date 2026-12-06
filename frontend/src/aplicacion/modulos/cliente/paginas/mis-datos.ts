import { DatePipe } from '@angular/common';
import { Component, OnInit, inject, signal } from '@angular/core';
import { NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { erroresPorCampo, mensajeDeError } from '../../../servicios/errores';
import { ClientePerfil } from '../../../modelos/portal';
import { PortalClienteServicio } from '../portal-cliente.servicio';

/** Mis datos (requisito `perfil-cliente`): el cliente cambia su teléfono y su correo. */
@Component({
  selector: 'app-mis-datos',
  imports: [ReactiveFormsModule, DatePipe],
  template: `
    <div class="pagina-cabecera">
      <div>
        <h1>Mis datos</h1>
        <p>Mantén al día tu teléfono y tu correo para recibir tus beneficios.</p>
      </div>
    </div>

    @if (aviso()) {
      <p class="alerta alerta-exito" role="status">{{ aviso() }}</p>
    }
    @if (error()) {
      <p class="alerta alerta-error" role="alert">{{ error() }}</p>
    }

    @if (perfil(); as p) {
      <div class="rejilla">
        <section class="tarjeta" aria-labelledby="t-identidad">
          <h2 id="t-identidad">Tu identidad</h2>
          <dl class="datos">
            <dt>Nombre</dt><dd>{{ p.nombres }} {{ p.apellidos }}</dd>
            <dt>DNI</dt><dd>{{ p.dni }}</dd>
            <dt>Socio desde</dt><dd>{{ p.fecha_registro | date: "d 'de' MMMM 'de' y" }}</dd>
          </dl>
          <p class="texto-auxiliar">Para corregir tu nombre o tu DNI, registra un caso en Soporte con la categoría «Datos personales».</p>
        </section>

        <section class="tarjeta" aria-labelledby="t-contacto">
          <h2 id="t-contacto">Contacto</h2>
          <form [formGroup]="form" (ngSubmit)="guardar()" novalidate>
            <div class="campo">
              <label for="telefono">Teléfono</label>
              <input id="telefono" type="tel" formControlName="telefono" maxlength="20" [attr.aria-invalid]="invalido('telefono')" />
              @if (invalido('telefono')) {
                <span class="error-campo">{{ errores()['telefono'] ?? 'Escribe un teléfono de 6 a 20 dígitos.' }}</span>
              }
            </div>
            <div class="campo">
              <label for="correo">Correo</label>
              <input id="correo" type="email" formControlName="correo" maxlength="100" [attr.aria-invalid]="invalido('correo')" />
              <span class="ayuda">Es el correo con el que ingresas al portal.</span>
              @if (invalido('correo')) {
                <span class="error-campo">{{ errores()['correo'] ?? 'Escribe un correo válido.' }}</span>
              }
            </div>
            <button type="submit" class="btn btn-primario" [disabled]="guardando()">
              {{ guardando() ? 'Guardando…' : 'Guardar cambios' }}
            </button>
          </form>
        </section>
      </div>
    } @else if (!error()) {
      <p class="texto-secundario" role="status">Cargando tus datos…</p>
    }
  `,
  styles: `
    .rejilla { display: grid; grid-template-columns: 1fr 1fr; gap: var(--espacio-4); align-items: start; }
    h2 { font-size: var(--texto-titulo-tarjeta); margin-bottom: var(--espacio-3); }
    .datos { display: grid; grid-template-columns: max-content 1fr; gap: var(--espacio-2) var(--espacio-4); margin: 0 0 var(--espacio-4); }
    .datos dt { color: var(--color-texto-secundario); }
    .datos dd { margin: 0; }
    @media (max-width: 900px) { .rejilla { grid-template-columns: 1fr; } }
  `,
})
export class MisDatos implements OnInit {
  private readonly portal = inject(PortalClienteServicio);
  private readonly fb = inject(NonNullableFormBuilder);
  readonly perfil = signal<ClientePerfil | null>(null);
  readonly guardando = signal(false);
  readonly aviso = signal<string | null>(null);
  readonly error = signal<string | null>(null);
  readonly errores = signal<Record<string, string>>({});

  readonly form = this.fb.group({
    telefono: ['', [Validators.required, Validators.pattern(/^\+?[0-9 ]{6,20}$/)]],
    correo: ['', [Validators.required, Validators.email]],
  });

  ngOnInit(): void {
    this.portal.inicio().subscribe({
      next: (i) => {
        this.perfil.set(i.perfil);
        this.form.setValue({ telefono: i.perfil.telefono, correo: i.perfil.correo });
      },
      error: (e) => this.error.set(mensajeDeError(e, 'No se pudieron cargar tus datos.')),
    });
  }

  invalido(campo: 'telefono' | 'correo'): boolean {
    const c = this.form.controls[campo];
    return (c.invalid && c.touched) || !!this.errores()[campo];
  }

  guardar(): void {
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      return;
    }
    this.guardando.set(true);
    this.aviso.set(null);
    this.error.set(null);
    this.errores.set({});
    this.portal.actualizarDatos(this.form.getRawValue()).subscribe({
      next: (p) => {
        this.guardando.set(false);
        this.perfil.set(p);
        this.aviso.set('Datos actualizados.');
      },
      error: (e) => {
        this.guardando.set(false);
        this.errores.set(erroresPorCampo(e));
        this.error.set(mensajeDeError(e, 'No se pudieron guardar tus datos.'));
      },
    });
  }
}
