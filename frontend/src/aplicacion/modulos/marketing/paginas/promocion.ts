import { DatePipe, DecimalPipe } from '@angular/common';
import { Component, OnInit, computed, inject, input, signal } from '@angular/core';
import { FormsModule, NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { Router, RouterLink } from '@angular/router';
import { mensajeDeError } from '../../../servicios/errores';
import { toSignal } from '@angular/core/rxjs-interop';
import { CatalogosServicio } from '../../../servicios/catalogos';
import { PromocionDetalle, PromocionIn, SegmentoResumen } from '../../../modelos/marketing';
import { AplicaA, OPCIONES_APLICA_A } from '../../../modelos/portal';
import { SesionServicio } from '../../../sesion/sesion.servicio';
import { InsigniaEstado } from '../../../compartido/componentes/insignia-estado';
import { MarketingServicio } from '../marketing.servicio';

function hoy(): string {
  const d = new Date();
  return new Date(d.getTime() - d.getTimezoneOffset() * 60000).toISOString().slice(0, 10);
}

@Component({
  selector: 'app-promocion-marketing',
  imports: [ReactiveFormsModule, FormsModule, RouterLink, InsigniaEstado, DatePipe, DecimalPipe],
  templateUrl: './promocion.html',
  styleUrl: './promocion.scss',
})
export class PromocionMarketing implements OnInit {
  private readonly servicio = inject(MarketingServicio);
  private readonly router = inject(Router);
  private readonly sesion = inject(SesionServicio);
  private readonly fb = inject(NonNullableFormBuilder);

  /** Id de la ruta (vacío al crear). */
  readonly id = input<string>();
  /** ?creada=1 después de crear. */
  readonly creada = input<string>();

  readonly esAdmin = computed(() => this.sesion.usuario()?.rol === 'Administrador');
  readonly promocion = signal<PromocionDetalle | null>(null);
  readonly segmentos = signal<SegmentoResumen[]>([]);
  readonly elegidos = signal<number[]>([]);
  readonly error = signal<string | null>(null);
  readonly aviso = signal<string | null>(null);
  readonly guardando = signal(false);
  readonly intento = signal(false);
  observacion = '';
  readonly intentoDevolver = signal(false);
  motivoSuspension = '';
  readonly intentoSuspender = signal(false);
  readonly juegos = toSignal(inject(CatalogosServicio).juegos(), { initialValue: [] });
  readonly opcionesAplicaA = OPCIONES_APLICA_A;

  readonly esNueva = computed(() => !this.id());
  readonly editable = computed(() => this.esNueva() || this.promocion()?.estado === 'Borrador');

  readonly form = this.fb.group({
    codigo: ['', [Validators.required, Validators.maxLength(20)]],
    nombre: ['', [Validators.required, Validators.maxLength(100)]],
    descripcion: ['', [Validators.required, Validators.maxLength(500)]],
    descuento: [10, [Validators.required, Validators.min(0), Validators.max(100)]],
    puntos_requeridos: [0, [Validators.required, Validators.min(0)]],
    cupos: [50, [Validators.required, Validators.min(1)]],
    fecha_inicio: [hoy(), Validators.required],
    fecha_fin: [hoy(), Validators.required],
    aplica_a: ['Todos' as AplicaA, Validators.required],
    tope_descuento: [null as number | null, [Validators.min(0.01), Validators.max(100000)]],
    id_juego: [null as number | null],
  });

  ngOnInit(): void {
    this.servicio.segmentos().subscribe({ next: (d) => this.segmentos.set(d.segmentos), error: () => undefined });
    if (this.creada()) this.aviso.set('Promoción creada. Queda pendiente de aprobación del Administrador.');
    const id = Number(this.id());
    if (id) {
      this.servicio.promocion(id).subscribe({
        next: (p) => this.mostrar(p),
        error: (e) => this.error.set(mensajeDeError(e, 'No se pudo cargar la promoción.')),
      });
    }
  }

  alternarSegmento(id: number, marcado: boolean): void {
    this.elegidos.update((lista) => (marcado ? [...lista, id] : lista.filter((s) => s !== id)));
  }

  fechasInvertidas(): boolean {
    const { fecha_inicio, fecha_fin } = this.form.getRawValue();
    return !!fecha_inicio && !!fecha_fin && fecha_fin < fecha_inicio;
  }

  invalido(campo: keyof typeof this.form.controls): boolean {
    const c = this.form.controls[campo];
    return c.invalid && (c.touched || this.intento());
  }

  guardar(): void {
    this.intento.set(true);
    if (this.form.invalid || this.fechasInvertidas() || this.elegidos().length === 0) {
      this.form.markAllAsTouched();
      return;
    }
    const valores = this.form.getRawValue();
    const datos: PromocionIn = {
      ...valores,
      // Un campo numérico vacío llega como null o ''
      tope_descuento: valores.tope_descuento ? Number(valores.tope_descuento) : null,
      segmentos: this.elegidos(),
    };
    this.guardando.set(true);
    this.error.set(null);
    this.aviso.set(null);
    const id = Number(this.id());
    const peticion = id ? this.servicio.actualizar(id, datos) : this.servicio.crear(datos);
    peticion.subscribe({
      next: (p) => {
        this.guardando.set(false);
        if (id) {
          this.mostrar(p);
          this.aviso.set('Cambios guardados. La promoción sigue pendiente de aprobación.');
        } else {
          this.router.navigate(['/marketing/promociones', p.id_promocion], { queryParams: { creada: 1 } });
        }
      },
      error: (e) => {
        this.guardando.set(false);
        this.error.set(mensajeDeError(e, 'No se pudo guardar la promoción.'));
      },
    });
  }

  aprobar(): void {
    const p = this.promocion();
    if (!p) return;
    this.guardando.set(true);
    this.error.set(null);
    this.servicio.aprobar(p.id_promocion).subscribe({
      next: (r) => {
        this.guardando.set(false);
        this.aviso.set(
          r.estado === 'Activa'
            ? `Promoción aprobada y activa. Se avisó a ${r.avisos} ${r.avisos === 1 ? 'cliente' : 'clientes'}.`
            : 'Promoción aprobada. Se activará y avisará a los clientes en su fecha de inicio.',
        );
        this.recargar(p.id_promocion);
      },
      error: (e) => {
        this.guardando.set(false);
        this.error.set(mensajeDeError(e));
      },
    });
  }

  devolver(): void {
    const p = this.promocion();
    this.intentoDevolver.set(true);
    if (!p || !this.observacion.trim()) return;
    this.guardando.set(true);
    this.error.set(null);
    this.servicio.devolver(p.id_promocion, this.observacion.trim()).subscribe({
      next: (r) => {
        this.guardando.set(false);
        this.observacion = '';
        this.intentoDevolver.set(false);
        this.aviso.set('Promoción devuelta a Marketing con tu observación.');
        this.mostrar(r);
      },
      error: (e) => {
        this.guardando.set(false);
        this.error.set(mensajeDeError(e));
      },
    });
  }

  /** Marketing o el Administrador (requisito `gestion-promociones`). */
  suspender(): void {
    const p = this.promocion();
    this.intentoSuspender.set(true);
    if (!p || !this.motivoSuspension.trim()) return;
    this.guardando.set(true);
    this.error.set(null);
    this.aviso.set(null);
    this.servicio.suspender(p.id_promocion, this.motivoSuspension.trim()).subscribe({
      next: (r) => {
        this.guardando.set(false);
        this.motivoSuspension = '';
        this.intentoSuspender.set(false);
        this.aviso.set(
          r.avisos > 0
            ? `Promoción suspendida. Se avisó a ${r.avisos} ${r.avisos === 1 ? 'cliente' : 'clientes'}.`
            : 'Promoción suspendida.',
        );
        this.recargar(p.id_promocion);
      },
      error: (e) => {
        this.guardando.set(false);
        this.error.set(mensajeDeError(e, 'No se pudo suspender la promoción.'));
      },
    });
  }

  /** Solo el Administrador. */
  reactivar(): void {
    const p = this.promocion();
    if (!p) return;
    this.guardando.set(true);
    this.error.set(null);
    this.aviso.set(null);
    this.servicio.reactivar(p.id_promocion).subscribe({
      next: (r) => {
        this.guardando.set(false);
        const textos: Record<string, string> = {
          Activa: `Promoción reactivada y activa. Se avisó a ${r.avisos} ${r.avisos === 1 ? 'cliente' : 'clientes'}.`,
          Aprobada: 'Promoción reactivada. Se activará en su fecha de inicio.',
          Agotada: 'Promoción reactivada, pero ya no le quedan cupos: queda Agotada.',
        };
        this.aviso.set(textos[r.estado] ?? 'Promoción reactivada.');
        this.recargar(p.id_promocion);
      },
      error: (e) => {
        this.guardando.set(false);
        this.error.set(mensajeDeError(e, 'No se pudo reactivar la promoción.'));
      },
    });
  }

  private recargar(id: number): void {
    this.servicio.promocion(id).subscribe((p) => this.mostrar(p));
  }

  private mostrar(p: PromocionDetalle): void {
    this.promocion.set(p);
    this.elegidos.set([...p.ids_segmentos]);
    this.form.setValue({
      codigo: p.codigo,
      nombre: p.nombre,
      descripcion: p.descripcion,
      descuento: Number(p.descuento),
      puntos_requeridos: p.puntos_requeridos,
      cupos: p.cupos,
      fecha_inicio: p.fecha_inicio,
      fecha_fin: p.fecha_fin,
      aplica_a: p.aplica_a,
      tope_descuento: p.tope_descuento ? Number(p.tope_descuento) : null,
      id_juego: p.id_juego,
    });
  }
}
