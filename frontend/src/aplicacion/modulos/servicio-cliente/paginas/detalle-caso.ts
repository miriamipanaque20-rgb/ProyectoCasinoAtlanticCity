import { Component, OnInit, computed, inject, input, numberAttribute, signal } from '@angular/core';
import { FormsModule, NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { mensajeDeError } from '../../../servicios/errores';
import { CasoDetalle, EstadoCaso } from '../../../modelos/portal';
import { VistaCaso } from '../../../compartido/casos/vista-caso';
import { ServicioClienteServicio } from '../servicio-cliente.servicio';

/** Transiciones permitidas (Anexo 6.4): el estado solo avanza. */
const SIGUIENTES: Record<EstadoCaso, EstadoCaso[]> = {
  Pendiente: ['En proceso', 'Resuelta'],
  'En proceso': ['Resuelta'],
  Resuelta: [],
};

@Component({
  selector: 'app-detalle-caso-servicio',
  imports: [VistaCaso, RouterLink, ReactiveFormsModule, FormsModule],
  template: `
    <a routerLink="/servicio-cliente/casos" class="volver">Volver a casos</a>
    @if (caso(); as c) {
      <app-vista-caso [caso]="c" [mostrarCliente]="true">
        @if (siguientes().length > 0) {
          <section class="tarjeta" aria-labelledby="t-atender">
            <h2 id="t-atender">Atender el caso</h2>
            @if (error()) {
              <p class="alerta alerta-error" role="alert">{{ error() }}</p>
            }
            <form [formGroup]="form" (ngSubmit)="guardar()" novalidate>
              <fieldset class="campo estados">
                <legend>Nuevo estado</legend>
                @for (e of siguientes(); track e) {
                  <label class="opcion">
                    <input type="radio" formControlName="estado" [value]="e" />
                    {{ e === 'En proceso' ? 'En proceso (tomar el caso)' : 'Resuelta (cerrar con solución)' }}
                  </label>
                }
              </fieldset>
              @if (form.controls.estado.value === 'Resuelta') {
                <div class="campo">
                  <label for="respuesta">Solución para el cliente</label>
                  <textarea id="respuesta" formControlName="respuesta" maxlength="500" rows="4"
                    [attr.aria-invalid]="faltaRespuesta()"
                    placeholder="Explica qué se hizo para resolver el caso. El cliente la verá en su portal."></textarea>
                  @if (faltaRespuesta()) {
                    <span class="error-campo">La solución es obligatoria para resolver el caso.</span>
                  }
                </div>
              }
              <div class="campo">
                <label for="comentario">Comentario interno (opcional)</label>
                <input id="comentario" type="text" formControlName="comentario" maxlength="500" />
              </div>
              <button type="submit" class="btn btn-primario" [disabled]="guardando()">
                {{ guardando() ? 'Guardando…' : 'Guardar cambio de estado' }}
              </button>
            </form>
          </section>
        }
        @if (c.estado !== 'Resuelta') {
          <section class="tarjeta" aria-labelledby="t-comentar">
            <h2 id="t-comentar">Escribir al cliente</h2>
            <p class="texto-secundario ayuda-comentario">Sin cambiar el estado. El cliente recibe un aviso en su portal.</p>
            <div class="campo">
              <label for="comentario-cliente" class="solo-lectores">Comentario para el cliente</label>
              <textarea id="comentario-cliente" rows="3" maxlength="500" [(ngModel)]="comentarioCliente"></textarea>
            </div>
            @if (errorComentario()) {
              <p class="alerta alerta-error" role="alert">{{ errorComentario() }}</p>
            }
            <button type="button" class="btn btn-secundario" (click)="comentar()" [disabled]="guardando()">Enviar comentario</button>
          </section>
        }
        @if (guardado()) {
          <p class="alerta alerta-exito" role="status">{{ guardado() }}</p>
        }
      </app-vista-caso>
    } @else if (errorCarga()) {
      <div class="tarjeta vacio">
        <p>{{ errorCarga() }}</p>
        <a routerLink="/servicio-cliente/casos" class="btn btn-secundario">Ir a la bandeja</a>
      </div>
    } @else {
      <p class="texto-secundario" role="status">Cargando el caso…</p>
    }
  `,
  styles: `
    .volver { display: inline-block; margin-bottom: var(--espacio-4); }
    h2 { font-size: var(--texto-titulo-tarjeta); margin-bottom: var(--espacio-3); }
    .estados { border: none; padding: 0; margin-inline: 0; }
    .estados legend { font-weight: 700; font-size: var(--texto-auxiliar); padding: 0; margin-bottom: 6px; }
    .opcion { display: flex; align-items: center; gap: var(--espacio-2); font-weight: 400 !important;
      font-size: var(--texto-cuerpo) !important; cursor: pointer; }
    .opcion input { width: auto; min-height: auto; }
    .ayuda-comentario { margin-bottom: var(--espacio-3); }
  `,
})
export class DetalleCasoServicio implements OnInit {
  private readonly servicio = inject(ServicioClienteServicio);
  private readonly fb = inject(NonNullableFormBuilder);
  readonly id = input.required({ transform: numberAttribute });

  readonly caso = signal<CasoDetalle | null>(null);
  readonly errorCarga = signal<string | null>(null);
  readonly error = signal<string | null>(null);
  readonly guardando = signal(false);
  readonly guardado = signal<string | null>(null);
  readonly intentoResolver = signal(false);
  readonly siguientes = computed(() => SIGUIENTES[this.caso()?.estado ?? 'Resuelta']);

  readonly form = this.fb.group({
    estado: ['' as EstadoCaso | '', Validators.required],
    respuesta: [''],
    comentario: [''],
  });

  ngOnInit(): void {
    this.servicio.caso(this.id()).subscribe({
      next: (c) => this.mostrar(c),
      error: (e) => this.errorCarga.set(mensajeDeError(e, 'No se pudo cargar el caso.')),
    });
  }

  faltaRespuesta(): boolean {
    return this.intentoResolver() && !this.form.controls.respuesta.value.trim();
  }

  guardar(): void {
    const { estado, respuesta, comentario } = this.form.getRawValue();
    if (!estado) {
      this.error.set('Elige el nuevo estado del caso.');
      return;
    }
    if (estado === 'Resuelta' && !respuesta.trim()) {
      this.intentoResolver.set(true);
      return;
    }
    this.error.set(null);
    this.guardado.set(null);
    this.guardando.set(true);
    this.servicio
      .cambiarEstado(this.id(), estado, estado === 'Resuelta' ? respuesta.trim() : null, comentario.trim() || null)
      .subscribe({
        next: (c) => {
          this.guardando.set(false);
          this.guardado.set(estado === 'Resuelta' ? 'Caso resuelto. El cliente ya puede ver la solución.' : 'Caso en proceso. Quedaste como responsable.');
          this.mostrar(c);
        },
        error: (e) => {
          this.guardando.set(false);
          this.error.set(mensajeDeError(e));
        },
      });
  }

  comentarioCliente = '';
  readonly errorComentario = signal<string | null>(null);

  /** Comentario al cliente sin cambiar el estado (requisito `atencion-cliente`). */
  comentar(): void {
    const texto = this.comentarioCliente.trim();
    if (!texto) {
      this.errorComentario.set('Escribe el comentario.');
      return;
    }
    this.errorComentario.set(null);
    this.guardado.set(null);
    this.guardando.set(true);
    this.servicio.comentarCaso(this.id(), texto).subscribe({
      next: (c) => {
        this.guardando.set(false);
        this.comentarioCliente = '';
        this.guardado.set('Comentario enviado. El cliente recibió un aviso.');
        this.mostrar(c);
      },
      error: (e) => {
        this.guardando.set(false);
        this.errorComentario.set(mensajeDeError(e, 'No se pudo enviar el comentario.'));
      },
    });
  }

  private mostrar(c: CasoDetalle): void {
    this.caso.set(c);
    this.intentoResolver.set(false);
    this.form.reset({ estado: SIGUIENTES[c.estado][0] ?? '', respuesta: '', comentario: '' });
  }
}
