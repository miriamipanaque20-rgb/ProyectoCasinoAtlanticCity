import { DatePipe, DecimalPipe } from '@angular/common';
import { Component, ElementRef, OnInit, computed, inject, input, numberAttribute, signal, viewChild } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import { FormsModule, NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { CatalogosServicio } from '../../../servicios/catalogos';
import { SesionServicio } from '../../../sesion/sesion.servicio';
import { mensajeDeError } from '../../../servicios/errores';
import { CasoResumen, ClientePerfil, Pagina } from '../../../modelos/portal';
import { InsigniaEstado } from '../../../compartido/componentes/insignia-estado';
import { Paginador } from '../../../compartido/componentes/paginador';
import { TablaCasos } from '../componentes/tabla-casos';
import { Comprobante, ServicioClienteServicio, Visita } from '../servicio-cliente.servicio';

/** Puntos por consumo (Anexo 6.2): 1 por cada S/ 10 completos. */
const SOLES_POR_PUNTO = 10;
const NUMERO_COMPROBANTE = /^[A-Za-z][0-9]{3}-[0-9]{1,8}$/;

function hoyIso(): string {
  const d = new Date();
  return new Date(d.getTime() - d.getTimezoneOffset() * 60000).toISOString().slice(0, 10);
}

@Component({
  selector: 'app-perfil-cliente',
  imports: [RouterLink, DatePipe, DecimalPipe, ReactiveFormsModule, FormsModule, Paginador, TablaCasos, InsigniaEstado],
  templateUrl: './perfil-cliente.html',
  styleUrl: './perfil-cliente.scss',
})
export class PerfilCliente implements OnInit {
  private readonly servicio = inject(ServicioClienteServicio);
  private readonly fb = inject(NonNullableFormBuilder);
  readonly id = input.required({ transform: numberAttribute });
  readonly juegos = toSignal(inject(CatalogosServicio).juegos(), { initialValue: [] });

  readonly perfil = signal<ClientePerfil | null>(null);
  readonly visitas = signal<Pagina<Visita> | null>(null);
  readonly casos = signal<Pagina<CasoResumen> | null>(null);
  readonly error = signal<string | null>(null);
  readonly aviso = signal<string | null>(null);
  readonly editando = signal(false);
  readonly guardando = signal(false);
  readonly registrandoVisita = signal(false);
  readonly comprobantes = signal<Comprobante[] | null>(null);
  readonly registrandoComprobante = signal(false);
  readonly activando = signal(false);
  private readonly sesion = inject(SesionServicio);
  readonly esAdmin = computed(() => this.sesion.usuario()?.rol === 'Administrador');
  readonly mostrarRestablecer = signal(false);
  readonly procesandoAcceso = signal(false);
  temporal = '';
  readonly hoy = hoyIso();
  private readonly anulacionDialogo = viewChild.required<ElementRef<HTMLDialogElement>>('anulacionDialogo');
  private readonly ajusteDialogo = viewChild.required<ElementRef<HTMLDialogElement>>('ajusteDialogo');
  readonly porAnular = signal<Comprobante | null>(null);
  readonly enviando = signal(false);
  readonly errorDialogo = signal<string | null>(null);
  motivo = '';
  puntosAjuste: number | null = null;
  /** ?registrado=1 cuando se llega desde el registro del cliente. */
  readonly registrado = input<string>();
  idJuego: number | null = null;

  readonly contacto = this.fb.group({
    nombres: ['', Validators.required],
    apellidos: ['', Validators.required],
    telefono: ['', [Validators.required, Validators.pattern(/^\+?[0-9 ]{6,20}$/)]],
    correo: ['', [Validators.required, Validators.email]],
  });

  readonly comprobante = this.fb.group({
    tipo: this.fb.control<'Boleta' | 'Factura'>('Boleta'),
    numero: ['', [Validators.required, Validators.pattern(NUMERO_COMPROBANTE)]],
    fecha_emision: [this.hoy, Validators.required],
    total: this.fb.control<number | null>(null, [Validators.required, Validators.min(0.01)]),
  });
  private readonly totalComprobante = signal<number | null>(null);
  /** Vista previa de los puntos que abonará el comprobante. */
  readonly puntosPorAbonar = computed(() => {
    const total = this.totalComprobante();
    return total && total > 0 ? Math.floor(total / SOLES_POR_PUNTO) : null;
  });

  readonly acceso = this.fb.group({
    password: ['', [Validators.required, Validators.minLength(8), Validators.pattern(/^(?=.*[A-Za-z])(?=.*[0-9]).+$/)]],
  });

  constructor() {
    this.comprobante.controls.total.valueChanges.subscribe((v) => this.totalComprobante.set(v));
  }

  ngOnInit(): void {
    this.servicio.cliente(this.id()).subscribe({
      next: (p) => this.perfil.set(p),
      error: (e) => this.error.set(mensajeDeError(e, 'No se pudo cargar el perfil.')),
    });
    this.cargarVisitas(1);
    this.cargarCasos(1);
    this.cargarComprobantes();
  }

  cargarComprobantes(): void {
    this.servicio.comprobantes(this.id()).subscribe({ next: (c) => this.comprobantes.set(c), error: () => undefined });
  }

  fechaFutura(): boolean {
    const f = this.comprobante.controls.fecha_emision.value;
    return !!f && f > this.hoy;
  }

  registrarComprobante(): void {
    if (this.comprobante.invalid || this.fechaFutura()) {
      this.comprobante.markAllAsTouched();
      return;
    }
    const datos = this.comprobante.getRawValue();
    this.registrandoComprobante.set(true);
    this.error.set(null);
    this.aviso.set(null);
    this.servicio
      .registrarComprobante(this.id(), { ...datos, numero: datos.numero.trim().toUpperCase(), total: datos.total ?? 0 })
      .subscribe({
        next: (r) => {
          this.registrandoComprobante.set(false);
          const numero = datos.numero.trim().toUpperCase();
          this.aviso.set(
            r.puntos > 0
              ? `Comprobante ${numero} registrado: +${r.puntos} puntos. Nuevo saldo: ${r.saldo.toLocaleString('es-PE')} pts.`
              : `Comprobante ${numero} registrado. No abona puntos porque el total es menor que S/ 10.`,
          );
          this.comprobante.reset({ tipo: datos.tipo, numero: '', fecha_emision: this.hoy, total: null });
          this.cargarComprobantes();
          this.servicio.cliente(this.id()).subscribe((p) => this.perfil.set(p));
        },
        error: (e) => {
          this.registrandoComprobante.set(false);
          this.error.set(mensajeDeError(e, 'No se pudo registrar el comprobante.'));
        },
      });
  }

  abrirAnulacion(c: Comprobante): void {
    this.porAnular.set(c);
    this.motivo = '';
    this.errorDialogo.set(null);
    this.anulacionDialogo().nativeElement.showModal();
  }

  /** Anula el comprobante y descuenta sus puntos (requisito `comprobantes`). */
  anular(c: Comprobante): void {
    if (!this.motivo.trim()) {
      this.errorDialogo.set('Escribe el motivo de la anulación.');
      return;
    }
    this.enviando.set(true);
    this.errorDialogo.set(null);
    this.servicio.anularComprobante(this.id(), c.id_comprobante, this.motivo.trim()).subscribe({
      next: (r) => {
        this.enviando.set(false);
        this.anulacionDialogo().nativeElement.close();
        this.aviso.set(
          `Comprobante ${r.numero} anulado` +
            (r.puntos_descontados > 0 ? `: -${r.puntos_descontados} puntos. Nuevo saldo: ${r.saldo.toLocaleString('es-PE')} pts.` : '.'),
        );
        this.actualizarSaldo(r.saldo);
        this.cargarComprobantes();
      },
      error: (e) => {
        this.enviando.set(false);
        this.errorDialogo.set(mensajeDeError(e, 'No se pudo anular el comprobante.'));
      },
    });
  }

  abrirAjuste(): void {
    this.motivo = '';
    this.puntosAjuste = null;
    this.errorDialogo.set(null);
    this.ajusteDialogo().nativeElement.showModal();
  }

  /** Solo el Administrador: suma o resta puntos con motivo (requisito `puntos-cliente`). */
  ajustar(): void {
    const puntos = Number(this.puntosAjuste);
    if (!Number.isInteger(puntos) || puntos === 0 || Math.abs(puntos) > 10000) {
      this.errorDialogo.set('Indica un número entero distinto de cero, entre -10,000 y 10,000.');
      return;
    }
    if (!this.motivo.trim()) {
      this.errorDialogo.set('Escribe el motivo del ajuste.');
      return;
    }
    this.enviando.set(true);
    this.errorDialogo.set(null);
    this.servicio.ajustarPuntos(this.id(), puntos, this.motivo.trim()).subscribe({
      next: (r) => {
        this.enviando.set(false);
        this.ajusteDialogo().nativeElement.close();
        this.aviso.set(`Ajuste de ${puntos > 0 ? '+' : ''}${puntos} puntos guardado. Nuevo saldo: ${r.saldo.toLocaleString('es-PE')} pts.`);
        this.actualizarSaldo(r.saldo);
      },
      error: (e) => {
        this.enviando.set(false);
        this.errorDialogo.set(mensajeDeError(e, 'No se pudo guardar el ajuste.'));
      },
    });
  }

  private actualizarSaldo(saldo: number): void {
    const p = this.perfil();
    if (p) this.perfil.set({ ...p, saldo });
  }

  /** Contraseña temporal para un cliente que olvidó la suya (requisito `cuentas-usuarios`). */
  restablecer(): void {
    if (!/^(?=.*[A-Za-z])(?=.*\d).{8,}$/.test(this.temporal)) {
      this.error.set('La contraseña temporal debe tener al menos 8 caracteres, con letras y números.');
      return;
    }
    this.procesandoAcceso.set(true);
    this.error.set(null);
    this.aviso.set(null);
    this.servicio.restablecerContrasena(this.id(), this.temporal).subscribe({
      next: () => {
        this.procesandoAcceso.set(false);
        this.mostrarRestablecer.set(false);
        this.temporal = '';
        this.aviso.set('Contraseña restablecida. El cliente deberá cambiarla en su próximo ingreso.');
      },
      error: (e) => {
        this.procesandoAcceso.set(false);
        this.error.set(mensajeDeError(e, 'No se pudo restablecer la contraseña.'));
      },
    });
  }

  /** Solo el Administrador: bloquea o desbloquea el acceso del cliente. */
  cambiarAcceso(estadoActual: string): void {
    const p = this.perfil();
    if (!p?.id_usuario) return;
    const nuevo = estadoActual === 'Activo' ? 'Inactivo' : 'Activo';
    this.procesandoAcceso.set(true);
    this.error.set(null);
    this.aviso.set(null);
    this.servicio.cambiarEstadoUsuario(p.id_usuario, nuevo).subscribe({
      next: () => {
        this.procesandoAcceso.set(false);
        this.perfil.set({ ...p, estado: nuevo });
        this.aviso.set(nuevo === 'Inactivo' ? 'Se bloqueó el acceso del cliente al portal.' : 'Se desbloqueó el acceso del cliente.');
      },
      error: (e) => {
        this.procesandoAcceso.set(false);
        this.error.set(mensajeDeError(e, 'No se pudo cambiar el acceso.'));
      },
    });
  }

  darAcceso(): void {
    if (this.acceso.invalid) {
      this.acceso.markAllAsTouched();
      return;
    }
    this.activando.set(true);
    this.error.set(null);
    this.aviso.set(null);
    this.servicio.activarCliente(this.id(), this.acceso.getRawValue().password).subscribe({
      next: (p) => {
        this.activando.set(false);
        this.perfil.set(p);
        this.acceso.reset();
        this.aviso.set('Acceso activado. El cliente ya puede ingresar al portal con su correo y esta contraseña.');
      },
      error: (e) => {
        this.activando.set(false);
        this.error.set(mensajeDeError(e, 'No se pudo activar el acceso.'));
      },
    });
  }

  cargarVisitas(pagina: number): void {
    this.servicio.visitas(this.id(), pagina).subscribe({ next: (v) => this.visitas.set(v), error: () => undefined });
  }

  cargarCasos(pagina: number): void {
    this.servicio.casosDeCliente(this.id(), pagina).subscribe({ next: (c) => this.casos.set(c), error: () => undefined });
  }

  editar(): void {
    const p = this.perfil();
    if (!p) return;
    // Si el teléfono llega enmascarado (no Administrador), se pide escribirlo completo
    const telefono = p.telefono.startsWith('*') ? '' : p.telefono;
    this.contacto.setValue({ nombres: p.nombres, apellidos: p.apellidos, telefono, correo: p.correo });
    this.editando.set(true);
    this.aviso.set(null);
  }

  guardarContacto(): void {
    if (this.contacto.invalid) {
      this.contacto.markAllAsTouched();
      return;
    }
    this.guardando.set(true);
    this.error.set(null);
    this.servicio.actualizarCliente(this.id(), this.contacto.getRawValue()).subscribe({
      next: (p) => {
        this.perfil.set(p);
        this.guardando.set(false);
        this.editando.set(false);
        this.aviso.set('Datos de contacto actualizados.');
      },
      error: (e) => {
        this.guardando.set(false);
        this.error.set(mensajeDeError(e));
      },
    });
  }

  registrarVisita(): void {
    this.registrandoVisita.set(true);
    this.error.set(null);
    this.aviso.set(null);
    this.servicio.registrarVisita(this.id(), this.idJuego).subscribe({
      next: (r) => {
        this.registrandoVisita.set(false);
        const partes = [r.puntos_otorgados > 0 ? `+${r.puntos_otorgados} puntos para el cliente` : 'sin puntos: ya se otorgaron los de hoy'];
        if (r.puntos_referente > 0) partes.push(`+${r.puntos_referente} puntos para quien lo refirió`);
        this.aviso.set(`Visita registrada (${partes.join(' y ')}).`);
        this.idJuego = null;
        this.cargarVisitas(1);
        this.servicio.cliente(this.id()).subscribe((p) => this.perfil.set(p));
      },
      error: (e) => {
        this.registrandoVisita.set(false);
        this.error.set(mensajeDeError(e, 'No se pudo registrar la visita.'));
      },
    });
  }
}
