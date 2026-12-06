import { DecimalPipe } from '@angular/common';
import { Component, computed, inject, signal } from '@angular/core';
import { mensajeDeError } from '../../../servicios/errores';
import { ResumenComprobantes, ResumenImportacion } from '../../../modelos/reportes-e-importacion';
import { SesionServicio } from '../../../sesion/sesion.servicio';
import { AutomatizacionServicio, Exportacion, MAX_BYTES_CSV } from '../automatizacion.servicio';

/** Validación previa en el navegador (el backend vuelve a validar el archivo completo). */
export function validarCsv(archivo: File | null): string | null {
  if (!archivo) return 'Elige un archivo CSV.';
  if (!archivo.name.toLowerCase().endsWith('.csv')) return `«${archivo.name}» no es un archivo CSV.`;
  if (archivo.size > MAX_BYTES_CSV) return `«${archivo.name}» supera el límite de 1 MB.`;
  if (archivo.size === 0) return `«${archivo.name}» está vacío.`;
  return null;
}

/** Importación de inscripciones y membresías y exportación para los sistemas actuales (RF06, Anexo 6.5). */
@Component({
  selector: 'app-archivos-automatizacion',
  imports: [DecimalPipe],
  templateUrl: './archivos.html',
  styleUrl: './archivos.scss',
})
export class ArchivosAutomatizacion {
  private readonly servicio = inject(AutomatizacionServicio);
  private readonly sesion = inject(SesionServicio);
  readonly esAdmin = computed(() => this.sesion.usuario()?.rol === 'Administrador');

  /** Qué se importa: clientes (inscripciones y membresías) o comprobantes de consumo. */
  readonly tipo = signal<'clientes' | 'comprobantes'>('clientes');
  readonly resumenComprobantes = signal<ResumenComprobantes | null>(null);
  readonly columnasClientes = ['dni', 'nombres', 'apellidos', 'telefono', 'correo'];
  readonly columnasComprobantes = ['dni', 'tipo', 'numero', 'fecha_emision', 'total'];
  readonly archivo = signal<File | null>(null);
  readonly importando = signal(false);
  readonly resumen = signal<ResumenImportacion | null>(null);
  readonly errorImportacion = signal<string | null>(null);
  readonly exportando = signal<Exportacion | null>(null);
  readonly errorExportacion = signal<string | null>(null);

  cambiarTipo(tipo: 'clientes' | 'comprobantes'): void {
    this.tipo.set(tipo);
    this.resumen.set(null);
    this.resumenComprobantes.set(null);
    this.errorImportacion.set(null);
  }

  elegir(evento: Event): void {
    const entrada = evento.target as HTMLInputElement;
    const archivo = entrada.files?.[0] ?? null;
    this.archivo.set(archivo);
    this.resumen.set(null);
    this.resumenComprobantes.set(null);
    this.errorImportacion.set(archivo ? validarCsv(archivo) : null);
  }

  importar(): void {
    const archivo = this.archivo();
    const problema = validarCsv(archivo);
    if (problema || !archivo) {
      this.errorImportacion.set(problema);
      return;
    }
    this.importando.set(true);
    this.errorImportacion.set(null);
    this.resumen.set(null);
    this.resumenComprobantes.set(null);
    const fallo = (e: unknown) => {
      this.importando.set(false);
      this.errorImportacion.set(mensajeDeError(e, 'No se pudo importar el archivo.'));
    };
    if (this.tipo() === 'comprobantes') {
      this.servicio.importarComprobantes(archivo).subscribe({
        next: (r) => {
          this.importando.set(false);
          this.resumenComprobantes.set(r);
        },
        error: fallo,
      });
      return;
    }
    this.servicio.importar(archivo).subscribe({
      next: (r) => {
        this.importando.set(false);
        this.resumen.set(r);
      },
      error: (e) => {
        this.importando.set(false);
        this.errorImportacion.set(mensajeDeError(e, 'No se pudo importar el archivo.'));
      },
    });
  }

  exportar(tipo: Exportacion): void {
    this.exportando.set(tipo);
    this.errorExportacion.set(null);
    this.servicio.exportar(tipo).subscribe({
      next: () => this.exportando.set(null),
      error: (e) => {
        this.exportando.set(null);
        this.errorExportacion.set(mensajeDeError(e, 'No se pudo descargar el archivo.'));
      },
    });
  }
}
