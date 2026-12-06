import { DatePipe } from '@angular/common';
import { Component, inject, input, signal } from '@angular/core';
import { AdjuntosServicio } from '../../servicios/adjuntos';
import { mensajeDeError } from '../../servicios/errores';
import { Adjunto, CasoDetalle, HistorialCaso } from '../../modelos/portal';
import { InsigniaEstado } from '../componentes/insignia-estado';

/** Detalle de un caso: datos, solución, historial y adjuntos. Las acciones se proyectan desde el padre. */
@Component({
  selector: 'app-vista-caso',
  imports: [DatePipe, InsigniaEstado],
  templateUrl: './vista-caso.html',
  styleUrl: './vista-caso.scss',
})
export class VistaCaso {
  private readonly adjuntos = inject(AdjuntosServicio);
  readonly caso = input.required<CasoDetalle>();
  /** Muestra el nombre del cliente (vista de Servicio al Cliente). */
  readonly mostrarCliente = input(false);
  readonly errorDescarga = signal<string | null>(null);

  /** Qué pasó en un cambio de estado; la reapertura la hace el cliente. */
  textoCambio(h: HistorialCaso): string {
    if (!h.estado_anterior) return 'Caso registrado';
    if (h.es_cliente && h.estado_anterior === 'Resuelta') return 'El cliente reabrió el caso';
    return `Pasó de ${h.estado_anterior} a ${h.estado_nuevo}`;
  }

  /** Quién escribió o cambió: el cliente, el empleado o, sin ninguno, el Administrador. Vacío en el registro. */
  autor(h: HistorialCaso): string {
    if (h.es_cliente) return this.mostrarCliente() ? (h.cliente ?? 'Cliente') : 'Tú';
    if (h.empleado) return h.empleado;
    return h.estado_anterior || h.tipo === 'Comentario' ? 'Administrador' : '';
  }

  descargar(adjunto: Adjunto): void {
    this.errorDescarga.set(null);
    this.adjuntos.descargar(adjunto).subscribe({
      error: (e) => this.errorDescarga.set(mensajeDeError(e, 'No se pudo descargar el archivo.')),
    });
  }
}
