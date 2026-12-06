import { Component, OnInit, computed, inject, input, numberAttribute, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { mensajeDeError } from '../../../servicios/errores';
import { CasoDetalle } from '../../../modelos/portal';
import { VistaCaso } from '../../../compartido/casos/vista-caso';
import { PortalClienteServicio } from '../portal-cliente.servicio';

/** Días después del cierre en que el cliente puede reabrir un caso (requisito `atencion-cliente`). */
const DIAS_PARA_REABRIR = 15;

@Component({
  selector: 'app-detalle-caso-cliente',
  imports: [VistaCaso, RouterLink, FormsModule],
  template: `
    <a routerLink="/cliente/soporte" class="volver">Volver a soporte</a>
    @if (caso(); as c) {
      <app-vista-caso [caso]="c">
        @if (aviso()) {
          <p class="alerta alerta-exito" role="status">{{ aviso() }}</p>
        }
        @if (c.estado !== 'Resuelta') {
          <section class="tarjeta" aria-labelledby="t-comentar">
            <h2 id="t-comentar">Agregar información</h2>
            <p class="texto-secundario">Cuéntale a Servicio al Cliente algo más sobre tu caso. Lo verás en el historial.</p>
            <div class="campo">
              <label for="comentario" class="solo-lectores">Tu comentario</label>
              <textarea id="comentario" rows="3" maxlength="500" [(ngModel)]="texto"></textarea>
            </div>
            @if (error()) {
              <p class="alerta alerta-error" role="alert">{{ error() }}</p>
            }
            <button type="button" class="btn btn-primario" (click)="comentar()" [disabled]="enviando()">
              {{ enviando() ? 'Enviando…' : 'Enviar comentario' }}
            </button>
          </section>
        } @else if (puedeReabrir()) {
          <section class="tarjeta" aria-labelledby="t-reabrir">
            <h2 id="t-reabrir">¿La solución no te sirvió?</h2>
            <p class="texto-secundario">Puedes reabrir el caso hasta el {{ limiteReabrir() }}. Volverá a la bandeja de Servicio al Cliente.</p>
            <div class="campo">
              <label for="motivo">Qué pasó</label>
              <textarea id="motivo" rows="3" maxlength="500" [(ngModel)]="texto"></textarea>
            </div>
            @if (error()) {
              <p class="alerta alerta-error" role="alert">{{ error() }}</p>
            }
            <button type="button" class="btn btn-secundario" (click)="reabrir()" [disabled]="enviando()">
              {{ enviando() ? 'Reabriendo…' : 'Reabrir caso' }}
            </button>
          </section>
        } @else {
          <p class="texto-auxiliar">Pasaron más de {{ diasParaReabrir }} días desde el cierre. Si el problema continúa,
            <a routerLink="/cliente/soporte">registra un caso nuevo</a>.</p>
        }
      </app-vista-caso>
    } @else if (errorCarga()) {
      <div class="tarjeta vacio">
        <p>{{ errorCarga() }}</p>
        <a routerLink="/cliente/soporte" class="btn btn-secundario">Ir a mis casos</a>
      </div>
    } @else {
      <p class="texto-secundario" role="status">Cargando el caso…</p>
    }
  `,
  styles: `
    .volver { display: inline-block; margin-bottom: var(--espacio-4); }
    h2 { font-size: var(--texto-titulo-tarjeta); margin-bottom: var(--espacio-2); }
    .texto-secundario { margin-bottom: var(--espacio-3); }
  `,
})
export class DetalleCasoCliente implements OnInit {
  private readonly portal = inject(PortalClienteServicio);
  readonly id = input.required({ transform: numberAttribute });
  readonly caso = signal<CasoDetalle | null>(null);
  readonly errorCarga = signal<string | null>(null);
  readonly error = signal<string | null>(null);
  readonly aviso = signal<string | null>(null);
  readonly enviando = signal(false);
  readonly diasParaReabrir = DIAS_PARA_REABRIR;
  texto = '';

  private readonly limite = computed(() => {
    const cierre = this.caso()?.fecha_cierre;
    return cierre ? new Date(new Date(cierre).getTime() + DIAS_PARA_REABRIR * 86_400_000) : null;
  });
  readonly puedeReabrir = computed(() => {
    const limite = this.limite();
    return !!limite && Date.now() <= limite.getTime();
  });
  readonly limiteReabrir = computed(
    () => this.limite()?.toLocaleDateString('es-PE', { day: 'numeric', month: 'long' }) ?? '',
  );

  ngOnInit(): void {
    this.portal.miCaso(this.id()).subscribe({
      next: (c) => this.caso.set(c),
      error: (e) => this.errorCarga.set(mensajeDeError(e, 'No se pudo cargar el caso.')),
    });
  }

  comentar(): void {
    if (!this.texto.trim()) {
      this.error.set('Escribe tu comentario.');
      return;
    }
    this.enviar(this.portal.comentarCaso(this.id(), this.texto.trim()), 'Comentario enviado.');
  }

  reabrir(): void {
    if (!this.texto.trim()) {
      this.error.set('Cuéntanos por qué reabres el caso.');
      return;
    }
    this.enviar(this.portal.reabrirCaso(this.id(), this.texto.trim()), 'Reabriste el caso. Servicio al Cliente lo revisará de nuevo.');
  }

  private enviar(peticion: ReturnType<PortalClienteServicio['comentarCaso']>, exito: string): void {
    this.enviando.set(true);
    this.error.set(null);
    this.aviso.set(null);
    peticion.subscribe({
      next: (c) => {
        this.enviando.set(false);
        this.texto = '';
        this.caso.set(c);
        this.aviso.set(exito);
      },
      error: (e) => {
        this.enviando.set(false);
        this.error.set(mensajeDeError(e, 'No se pudo enviar. Intenta de nuevo.'));
      },
    });
  }
}
