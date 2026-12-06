import { DatePipe } from '@angular/common';
import { Component, ElementRef, HostListener, OnInit, inject, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { NavigationEnd, Router, RouterLink } from '@angular/router';
import { filter } from 'rxjs';
import { Aviso } from '../../../modelos/portal';
import { Icono } from '../../../compartido/plantilla/icono';
import { PortalClienteServicio } from '../portal-cliente.servicio';

/** Campana de avisos del cliente: cantidad de no leídos y panel con la lista (requisito `notificaciones`). */
@Component({
  selector: 'app-campana-avisos',
  imports: [Icono, DatePipe, RouterLink],
  template: `
    <button type="button" class="campana" (click)="alternar()" [attr.aria-expanded]="abierto()"
      aria-controls="panel-avisos" [attr.aria-label]="etiqueta()">
      <app-icono nombre="campana" />
      @if (noLeidas() > 0) {
        <span class="contador" aria-hidden="true">{{ noLeidas() > 9 ? '9+' : noLeidas() }}</span>
      }
    </button>
    @if (abierto()) {
      <div class="panel" id="panel-avisos" role="dialog" aria-label="Avisos">
        <p class="titulo">Avisos</p>
        @if (avisos(); as lista) {
          @if (lista.length > 0) {
            <ul>
              @for (a of lista; track a.id_notificacion) {
                <li [class.nuevo]="a.estado === 'No leida'">
                  @if (a.id_incidencia) {
                    <a [routerLink]="['/cliente/soporte', a.id_incidencia]" (click)="abierto.set(false)">{{ a.mensaje }}</a>
                  } @else if (a.id_promocion) {
                    <a routerLink="/cliente/promociones" (click)="abierto.set(false)">{{ a.mensaje }}</a>
                  } @else {
                    <span>{{ a.mensaje }}</span>
                  }
                  <span class="texto-auxiliar">{{ a.fecha | date: 'd MMM, HH:mm' }}</span>
                </li>
              }
            </ul>
          } @else {
            <p class="texto-secundario vacio-avisos">No tienes avisos por ahora.</p>
          }
        } @else {
          <p class="texto-secundario vacio-avisos" role="status">Cargando avisos…</p>
        }
      </div>
    }
  `,
  styles: `
    :host { position: relative; display: inline-flex; }
    .campana { position: relative; display: grid; place-items: center; width: 36px; height: 36px; border: none;
      border-radius: 50%; background: none; color: var(--color-texto); cursor: pointer; }
    .campana:hover { background: var(--color-fondo); }
    .contador { position: absolute; top: 2px; right: 0; min-width: 16px; height: 16px; padding: 0 4px; border-radius: 999px;
      background: var(--estado-error-texto); color: #fff; font: 600 10px/16px var(--fuente-cuerpo); text-align: center; }
    .panel { position: absolute; top: calc(100% + 8px); right: 0; z-index: 25; width: min(340px, 90vw);
      background: var(--color-tarjeta); border: 1px solid var(--color-borde); border-radius: var(--radio-tarjeta);
      box-shadow: 0 12px 32px rgba(11, 31, 75, 0.14); padding: var(--espacio-3) 0; }
    .titulo { font: 600 var(--texto-titulo-tarjeta) var(--fuente-titulos); padding: 0 var(--espacio-4) var(--espacio-2); }
    ul { list-style: none; margin: 0; padding: 0; max-height: 320px; overflow-y: auto; }
    li { display: flex; flex-direction: column; gap: 2px; padding: var(--espacio-3) var(--espacio-4);
      border-top: 1px solid var(--color-linea); }
    li.nuevo { background: var(--estado-info-fondo); }
    li a { color: var(--color-texto); font-weight: 500; }
    .vacio-avisos { padding: var(--espacio-2) var(--espacio-4); }
  `,
})
export class CampanaAvisos implements OnInit {
  private readonly portal = inject(PortalClienteServicio);
  private readonly elemento = inject(ElementRef<HTMLElement>);
  readonly noLeidas = signal(0);
  readonly avisos = signal<Aviso[] | null>(null);
  readonly abierto = signal(false);

  constructor() {
    // La cuenta se actualiza al cambiar de página (por ejemplo, después de un canje)
    inject(Router)
      .events.pipe(
        filter((e) => e instanceof NavigationEnd),
        takeUntilDestroyed(),
      )
      .subscribe(() => this.contar());
  }

  ngOnInit(): void {
    this.contar();
  }

  etiqueta(): string {
    const n = this.noLeidas();
    return n === 0 ? 'Avisos' : `Avisos, ${n} sin leer`;
  }

  alternar(): void {
    if (this.abierto()) {
      this.abierto.set(false);
      return;
    }
    this.abierto.set(true);
    this.avisos.set(null);
    this.portal.avisos().subscribe({
      next: (r) => {
        this.avisos.set(r.items);
        // Al abrir el panel los avisos quedan leídos (se siguen viendo resaltados mientras está abierto)
        if (this.noLeidas() > 0) {
          this.portal.marcarAvisosLeidos().subscribe({ next: () => this.noLeidas.set(0), error: () => undefined });
        }
      },
      error: () => this.avisos.set([]),
    });
  }

  @HostListener('document:keydown.escape')
  cerrarConEscape(): void {
    this.abierto.set(false);
  }

  @HostListener('document:click', ['$event'])
  cerrarAlHacerClicFuera(evento: MouseEvent): void {
    if (this.abierto() && !this.elemento.nativeElement.contains(evento.target as Node)) this.abierto.set(false);
  }

  private contar(): void {
    this.portal.avisosNoLeidos().subscribe({ next: (r) => this.noLeidas.set(r.no_leidas), error: () => undefined });
  }
}
