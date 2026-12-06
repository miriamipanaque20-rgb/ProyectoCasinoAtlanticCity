import { DecimalPipe } from '@angular/common';
import { Component, ElementRef, OnInit, inject, signal, viewChild } from '@angular/core';
import { RouterLink } from '@angular/router';
import { forkJoin } from 'rxjs';
import { mensajeDeError } from '../../../servicios/errores';
import { AplicaA, Promocion } from '../../../modelos/portal';
import { CuponCanje } from '../componentes/cupon-canje';
import { TarjetaPromocion } from '../componentes/tarjeta-promocion';
import { PortalClienteServicio } from '../portal-cliente.servicio';

/** Código recién generado, para mostrarlo en el diálogo (requisito `codigos-canje`). */
interface CodigoGenerado {
  codigo: string;
  descuento: number;
  vence: string;
  promocion: string;
  aplica_a: AplicaA;
  tope_descuento: number | null;
}

@Component({
  selector: 'app-promociones-cliente',
  imports: [TarjetaPromocion, CuponCanje, DecimalPipe, RouterLink],
  template: `
    <div class="pagina-cabecera">
      <div>
        <h1>Mis promociones</h1>
        <p>Beneficios pensados para tu nivel de socio.</p>
      </div>
      @if (saldo() !== null) {
        <p class="saldo">Saldo disponible: <strong>{{ saldo() | number }} pts</strong></p>
      }
    </div>

    @if (exito()) {
      <p class="alerta alerta-exito" role="status">{{ exito() }}</p>
    }
    @if (error()) {
      <p class="alerta alerta-error" role="alert">{{ error() }}</p>
    }

    @if (promociones(); as lista) {
      @if (lista.length > 0) {
        <div class="rejilla">
          @for (p of lista; track p.id_promocion) {
            <app-tarjeta-promocion [promocion]="p" [canjeable]="true" (usar)="confirmar($event)" />
          }
        </div>
        <p class="texto-auxiliar nota">
          Beneficios personales. Al usar una promoción recibes un código para presentar en la caja del casino.
        </p>
      } @else {
        <div class="tarjeta vacio">
          <p>No tienes promociones disponibles por ahora. Cada visita a sala te acerca a nuevos beneficios.</p>
        </div>
      }
    } @else if (!error()) {
      <p class="texto-secundario" role="status">Cargando promociones…</p>
    }

    <dialog #dialogo class="dialogo" aria-labelledby="t-confirmar" (close)="alCerrar()">
      @if (generado(); as g) {
        <h2 id="t-confirmar">Este es tu código</h2>
        <p>Preséntalo en la caja para recibir el descuento en tu próximo pago. No tienes que usarlo ahora.</p>
        <app-cupon-canje [codigo]="g.codigo" [descuento]="g.descuento" [promocion]="g.promocion" [vence]="g.vence"
          [aplicaA]="g.aplica_a" [tope]="g.tope_descuento" />
        <p class="texto-auxiliar">Puedes volver a verlo cuando quieras en «Mis códigos».</p>
        <div class="acciones">
          <a routerLink="/cliente/codigos" class="btn btn-primario" (click)="cerrar()">Ver mis códigos</a>
          <button type="button" class="btn btn-secundario" (click)="cerrar()">Cerrar</button>
        </div>
      } @else if (elegida(); as p) {
        <h2 id="t-confirmar">¿Usar «{{ p.nombre }}»?</h2>
        @if (p.puntos_requeridos > 0) {
          <p>Se descontarán <strong>{{ p.puntos_requeridos | number }} puntos</strong> de tu saldo.
            Te quedarán {{ (saldo() ?? 0) - p.puntos_requeridos | number }} puntos.</p>
        } @else {
          <p>Esta promoción no descuenta puntos.</p>
        }
        <p class="texto-auxiliar">Recibirás un código para presentar en la caja. Solo puedes usar cada promoción una vez.</p>
        <div class="acciones">
          <button type="button" class="btn btn-primario" (click)="canjear(p)" [disabled]="canjeando()">
            {{ canjeando() ? 'Usando…' : 'Usar promoción' }}
          </button>
          <button type="button" class="btn btn-secundario" (click)="cerrar()" [disabled]="canjeando()">Cancelar</button>
        </div>
      }
    </dialog>
  `,
  styles: `
    .saldo { color: var(--color-texto); align-self: center; }
    .rejilla { display: grid; grid-template-columns: repeat(auto-fill, minmax(260px, 1fr)); gap: var(--espacio-4); }
    .nota { margin-top: var(--espacio-4); }
    .dialogo { width: min(480px, calc(100vw - 32px)); border: 1px solid var(--color-borde); border-radius: var(--radio-tarjeta);
      padding: var(--espacio-5); color: var(--color-texto); box-shadow: 0 20px 48px rgba(11, 31, 75, 0.2); }
    .dialogo::backdrop { background: rgba(11, 31, 75, 0.45); }
    .dialogo h2 { margin-bottom: var(--espacio-3); }
    .dialogo p { margin-bottom: var(--espacio-3); }
    .dialogo app-cupon-canje { display: block; margin: var(--espacio-4) 0; }
    .acciones { display: flex; gap: var(--espacio-2); flex-wrap: wrap; margin-top: var(--espacio-4); }
  `,
})
export class PromocionesCliente implements OnInit {
  private readonly portal = inject(PortalClienteServicio);
  private readonly dialogo = viewChild.required<ElementRef<HTMLDialogElement>>('dialogo');
  readonly promociones = signal<Promocion[] | null>(null);
  readonly saldo = signal<number | null>(null);
  readonly error = signal<string | null>(null);
  readonly exito = signal<string | null>(null);
  readonly elegida = signal<Promocion | null>(null);
  readonly generado = signal<CodigoGenerado | null>(null);
  readonly canjeando = signal(false);

  ngOnInit(): void {
    this.cargar();
  }

  confirmar(p: Promocion): void {
    this.exito.set(null);
    this.error.set(null);
    this.generado.set(null);
    this.elegida.set(p);
    this.dialogo().nativeElement.showModal();
  }

  cerrar(): void {
    this.dialogo().nativeElement.close();
  }

  alCerrar(): void {
    this.elegida.set(null);
    this.generado.set(null);
  }

  canjear(p: Promocion): void {
    this.canjeando.set(true);
    this.portal.canjear(p.id_promocion).subscribe({
      next: (r) => {
        this.canjeando.set(false);
        // El diálogo queda abierto con el código: el cliente lo ve antes de cerrar
        this.generado.set({
          codigo: r.codigo,
          descuento: r.descuento,
          vence: r.vence,
          promocion: p.nombre,
          aplica_a: r.aplica_a,
          tope_descuento: r.tope_descuento,
        });
        this.exito.set(
          `Listo: usaste «${p.nombre}». Tu código es ${r.codigo}. Tu nuevo saldo es ${r.saldo.toLocaleString('es-PE')} pts.`,
        );
        this.cargar();
      },
      error: (e) => {
        this.canjeando.set(false);
        this.cerrar();
        this.error.set(mensajeDeError(e, 'No se pudo usar la promoción. Intenta de nuevo.'));
        this.cargar();
      },
    });
  }

  private cargar(): void {
    forkJoin({ inicio: this.portal.inicio(), promociones: this.portal.promociones() }).subscribe({
      next: ({ inicio, promociones }) => {
        this.saldo.set(inicio.perfil.saldo);
        this.promociones.set(promociones);
      },
      error: (e) => this.error.set(mensajeDeError(e, 'No se pudieron cargar tus promociones.')),
    });
  }
}
