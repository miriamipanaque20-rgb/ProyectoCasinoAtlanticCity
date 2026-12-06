import { DatePipe } from '@angular/common';
import { Component, computed, input, output, signal } from '@angular/core';
import { RouterLink, RouterLinkActive } from '@angular/router';
import { Icono, NombreIcono } from './icono';

export interface OpcionMenu {
  ruta: string;
  etiqueta: string;
  icono: NombreIcono;
}

/**
 * Estructura del portal (Anexo 1): sidebar navy de 240 px, cabecera con la ubicación y la fecha,
 * y el contenido. En pantallas angostas el sidebar se abre desde un botón de menú.
 */
@Component({
  selector: 'app-plantilla-portal',
  imports: [RouterLink, RouterLinkActive, Icono, DatePipe],
  templateUrl: './plantilla-portal.html',
  styleUrl: './plantilla-portal.scss',
})
export class PlantillaPortal {
  readonly seccion = input.required<string>();
  readonly menu = input.required<OpcionMenu[]>();
  readonly usuarioNombre = input.required<string>();
  readonly usuarioDetalle = input.required<string>();
  /** Ubicación actual, por ejemplo ['Cliente', 'Inicio']. */
  readonly ubicacion = input<string[]>([]);
  readonly salir = output<void>();

  readonly hoy = new Date();
  readonly menuAbierto = signal(false);
  readonly iniciales = computed(() =>
    this.usuarioNombre()
      .split(/\s+/)
      .filter(Boolean)
      .slice(0, 2)
      .map((p) => p[0]!.toUpperCase())
      .join(''),
  );

  alternarMenu(): void {
    this.menuAbierto.update((v) => !v);
  }

  cerrarMenu(): void {
    this.menuAbierto.set(false);
  }
}
