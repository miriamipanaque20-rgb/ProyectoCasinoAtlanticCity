import { Component, inject, input, output, signal } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import { NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { MAX_ADJUNTOS, validarAdjuntos } from '../../servicios/adjuntos';
import { NuevoCaso } from '../../servicios/casos';
import { CatalogosServicio } from '../../servicios/catalogos';
import { TIPOS_CASO, TipoCaso } from '../../modelos/portal';

/**
 * Formulario de queja, solicitud o problema con hasta 3 adjuntos (RF04, RF07).
 * Valida en el navegador; el backend vuelve a validar el contenido real de los archivos.
 */
@Component({
  selector: 'app-formulario-caso',
  imports: [ReactiveFormsModule],
  templateUrl: './formulario-caso.html',
  styleUrl: './formulario-caso.scss',
})
export class FormularioCaso {
  private readonly fb = inject(NonNullableFormBuilder);
  readonly categorias = toSignal(inject(CatalogosServicio).categorias(), { initialValue: [] });

  readonly enviando = input(false);
  readonly textoBoton = input('Enviar solicitud');
  readonly enviar = output<NuevoCaso>();

  readonly tipos = TIPOS_CASO;
  readonly maxAdjuntos = MAX_ADJUNTOS;
  readonly archivos = signal<File[]>([]);
  readonly errorArchivos = signal<string | null>(null);

  readonly form = this.fb.group({
    tipo: ['Solicitud' as TipoCaso, Validators.required],
    id_categoria: [0, Validators.min(1)],
    asunto: ['', [Validators.required, Validators.maxLength(150)]],
    descripcion: ['', [Validators.required, Validators.maxLength(500)]],
  });

  agregarArchivos(evento: Event): void {
    const campo = evento.target as HTMLInputElement;
    const nuevos = [...this.archivos(), ...Array.from(campo.files ?? [])];
    campo.value = '';
    const error = validarAdjuntos(nuevos);
    this.errorArchivos.set(error);
    if (!error) this.archivos.set(nuevos);
  }

  quitarArchivo(indice: number): void {
    this.archivos.update((lista) => lista.filter((_, i) => i !== indice));
    this.errorArchivos.set(null);
  }

  enviarFormulario(): void {
    const valores = this.form.getRawValue();
    const vacio = !valores.asunto.trim() || !valores.descripcion.trim();
    if (this.form.invalid || vacio) {
      if (!valores.asunto.trim()) this.form.controls.asunto.setErrors({ required: true });
      if (!valores.descripcion.trim()) this.form.controls.descripcion.setErrors({ required: true });
      this.form.markAllAsTouched();
      return;
    }
    this.enviar.emit({ ...valores, asunto: valores.asunto.trim(), descripcion: valores.descripcion.trim(),
      archivos: this.archivos() });
  }

  /** Lo llama el componente padre cuando el caso se registró. */
  reiniciar(): void {
    this.form.reset();
    this.archivos.set([]);
    this.errorArchivos.set(null);
  }

  invalido(campo: 'tipo' | 'id_categoria' | 'asunto' | 'descripcion'): boolean {
    const c = this.form.controls[campo];
    return c.invalid && c.touched;
  }

  tamanoLegible(bytes: number): string {
    return bytes >= 1024 * 1024 ? `${(bytes / (1024 * 1024)).toFixed(1)} MB` : `${Math.ceil(bytes / 1024)} KB`;
  }
}
