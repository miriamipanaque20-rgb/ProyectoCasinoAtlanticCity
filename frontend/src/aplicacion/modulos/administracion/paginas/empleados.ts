import { Component, ElementRef, OnInit, inject, signal, viewChild } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import { FormsModule, NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { erroresPorCampo, mensajeDeError } from '../../../servicios/errores';
import { Pagina } from '../../../modelos/portal';
import { InsigniaEstado } from '../../../compartido/componentes/insignia-estado';
import { Paginador } from '../../../compartido/componentes/paginador';
import { AdministracionServicio, Empleado } from '../administracion.servicio';

const PASSWORD = /^(?=.*[A-Za-z])(?=.*\d).{8,}$/;

/** Empleados (requisito `cuentas-usuarios`): lista, alta, restablecimiento de contraseña y bloqueo de accesos. */
@Component({
  selector: 'app-empleados-administracion',
  imports: [FormsModule, ReactiveFormsModule, Paginador, InsigniaEstado],
  template: `
    <div class="pagina-cabecera">
      <div>
        <h1>Empleados</h1>
        <p>Quién tiene acceso al portal, en qué gerencia y con qué estado.</p>
      </div>
      <button type="button" class="btn btn-primario" (click)="abrirAlta()">Registrar empleado</button>
    </div>

    @if (aviso()) {
      <p class="alerta alerta-exito" role="status">{{ aviso() }}</p>
    }
    @if (error()) {
      <p class="alerta alerta-error" role="alert">{{ error() }}</p>
    }

    <section class="tarjeta" aria-labelledby="t-empleados">
      <div class="tarjeta-cabecera filtros">
        <h2 id="t-empleados">Personal con acceso</h2>
        <div class="campo">
          <label for="f-gerencia">Gerencia</label>
          <select id="f-gerencia" [(ngModel)]="idGerencia" (ngModelChange)="cargar(1)">
            <option [ngValue]="null">Todas las gerencias</option>
            @for (g of gerencias(); track g.id_gerencia) {
              <option [ngValue]="g.id_gerencia">{{ g.nombre }}</option>
            }
          </select>
        </div>
        <form class="campo" (ngSubmit)="cargar(1)">
          <label for="f-texto">Buscar</label>
          <input id="f-texto" name="texto" type="search" [(ngModel)]="texto" placeholder="Código, nombre o correo" maxlength="100" />
        </form>
      </div>

      @if (empleados(); as e) {
        @if (e.items.length > 0) {
          <div class="tabla-contenedor">
            <table class="tabla">
              <thead>
                <tr>
                  <th scope="col">Código</th>
                  <th scope="col">Empleado</th>
                  <th scope="col">Gerencia</th>
                  <th scope="col">Estado</th>
                  <th scope="col"><span class="solo-lectores">Acciones</span></th>
                </tr>
              </thead>
              <tbody>
                @for (emp of e.items; track emp.id_empleado) {
                  <tr>
                    <td class="sin-salto codigo">{{ emp.codigo_empleado }}</td>
                    <td>
                      <span class="nombre">{{ emp.nombres }} {{ emp.apellidos }}</span>
                      <span class="texto-auxiliar detalle">{{ emp.cargo }} · {{ emp.correo }}</span>
                    </td>
                    <td>{{ emp.gerencia }}</td>
                    <td>
                      <app-insignia-estado [estado]="tono(emp)" [texto]="textoEstado(emp)" />
                    </td>
                    <td class="acciones-fila">
                      <button type="button" class="btn-enlace" (click)="abrirRestablecer(emp)">Restablecer contraseña</button>
                      <button type="button" class="btn-enlace" [class.peligro]="emp.estado === 'Activo'"
                        (click)="cambiarEstado(emp)" [disabled]="procesando() === emp.id_usuario">
                        {{ emp.estado === 'Activo' ? 'Bloquear acceso' : 'Desbloquear' }}
                      </button>
                    </td>
                  </tr>
                }
              </tbody>
            </table>
          </div>
          <app-paginador [pagina]="e.pagina" [tamano]="e.tamano" [total]="e.total" (cambiar)="cargar($event)" />
        } @else {
          <p class="vacio">No hay empleados con estos filtros.</p>
        }
      }
    </section>

    <!-- Alta de empleado -->
    <dialog #alta class="dialogo" aria-labelledby="t-alta">
      <h2 id="t-alta">Registrar empleado</h2>
      <p class="texto-secundario">El sistema le asigna el siguiente código. Entrégale su código y la contraseña temporal:
        deberá cambiarla en su primer ingreso.</p>
      <form [formGroup]="form" (ngSubmit)="registrar()" novalidate>
        <div class="fila">
          <div class="campo">
            <label for="nombres">Nombres</label>
            <input id="nombres" formControlName="nombres" maxlength="80" [attr.aria-invalid]="invalido('nombres')" />
          </div>
          <div class="campo">
            <label for="apellidos">Apellidos</label>
            <input id="apellidos" formControlName="apellidos" maxlength="100" [attr.aria-invalid]="invalido('apellidos')" />
          </div>
        </div>
        <div class="fila">
          <div class="campo">
            <label for="gerencia">Gerencia</label>
            <select id="gerencia" formControlName="id_gerencia" [attr.aria-invalid]="invalido('id_gerencia')">
              <option [ngValue]="0" disabled>Elige una gerencia</option>
              @for (g of gerencias(); track g.id_gerencia) {
                <option [ngValue]="g.id_gerencia">{{ g.nombre }}</option>
              }
            </select>
          </div>
          <div class="campo">
            <label for="cargo">Cargo</label>
            <input id="cargo" formControlName="cargo" maxlength="50" [attr.aria-invalid]="invalido('cargo')" />
          </div>
        </div>
        <div class="campo">
          <label for="correo-emp">Correo</label>
          <input id="correo-emp" type="email" formControlName="correo" maxlength="100" [attr.aria-invalid]="invalido('correo')" />
          @if (errores()['correo']) {
            <span class="error-campo">{{ errores()['correo'] }}</span>
          }
        </div>
        <div class="campo">
          <label for="password-emp">Contraseña temporal</label>
          <input id="password-emp" type="text" formControlName="password" maxlength="128" autocomplete="off"
            [attr.aria-invalid]="invalido('password')" aria-describedby="ayuda-pw" />
          <span id="ayuda-pw" class="ayuda">Al menos 8 caracteres, con letras y números.</span>
        </div>
        @if (errorAlta()) {
          <p class="alerta alerta-error" role="alert">{{ errorAlta() }}</p>
        }
        <div class="acciones">
          <button type="submit" class="btn btn-primario" [disabled]="enviando()">{{ enviando() ? 'Registrando…' : 'Registrar empleado' }}</button>
          <button type="button" class="btn btn-secundario" (click)="alta.close()">Cancelar</button>
        </div>
      </form>
    </dialog>

    <!-- Restablecer contraseña -->
    <dialog #restablecerDialogo class="dialogo" aria-labelledby="t-rest">
      @if (elegido(); as emp) {
        <h2 id="t-rest">Restablecer la contraseña de {{ emp.nombres }}</h2>
        <p class="texto-secundario">{{ emp.codigo_empleado }} · {{ emp.gerencia }}. Deberá cambiarla en su próximo ingreso.
          También se quita el bloqueo por intentos fallidos.</p>
        <div class="campo">
          <label for="temporal">Contraseña temporal</label>
          <input id="temporal" type="text" [(ngModel)]="temporal" autocomplete="off" maxlength="128" />
          <span class="ayuda">Al menos 8 caracteres, con letras y números.</span>
        </div>
        @if (errorRest()) {
          <p class="alerta alerta-error" role="alert">{{ errorRest() }}</p>
        }
        <div class="acciones">
          <button type="button" class="btn btn-primario" (click)="restablecer(emp)" [disabled]="enviando()">Restablecer</button>
          <button type="button" class="btn btn-secundario" (click)="restablecerDialogo.close()">Cancelar</button>
        </div>
      }
    </dialog>
  `,
  styles: `
    .filtros { flex-wrap: wrap; gap: var(--espacio-3); align-items: flex-end; }
    .filtros h2 { margin-right: auto; }
    .filtros .campo { margin-bottom: 0; min-width: 200px; }
    .codigo { font-weight: 600; letter-spacing: 0.02em; }
    .nombre, .detalle { display: block; }
    .acciones-fila { white-space: nowrap; text-align: right; }
    .acciones-fila .btn-enlace + .btn-enlace { margin-left: var(--espacio-4); }
    .peligro { color: var(--estado-error-texto); }
    .dialogo { width: min(560px, calc(100vw - 32px)); border: 1px solid var(--color-borde); border-radius: var(--radio-tarjeta);
      padding: var(--espacio-5); color: var(--color-texto); box-shadow: 0 20px 48px rgba(11, 31, 75, 0.2); }
    .dialogo::backdrop { background: rgba(11, 31, 75, 0.45); }
    .dialogo h2 { margin-bottom: var(--espacio-2); }
    .dialogo > .texto-secundario, .dialogo form { margin-bottom: var(--espacio-3); }
    .fila { display: grid; grid-template-columns: 1fr 1fr; gap: 0 var(--espacio-4); }
    .acciones { display: flex; gap: var(--espacio-2); flex-wrap: wrap; margin-top: var(--espacio-3); }
    @media (max-width: 600px) { .fila { grid-template-columns: 1fr; } .filtros .campo { min-width: 0; width: 100%; } }
  `,
})
export class EmpleadosAdministracion implements OnInit {
  private readonly servicio = inject(AdministracionServicio);
  private readonly fb = inject(NonNullableFormBuilder);
  private readonly alta = viewChild.required<ElementRef<HTMLDialogElement>>('alta');
  private readonly restablecerDialogo = viewChild.required<ElementRef<HTMLDialogElement>>('restablecerDialogo');
  readonly gerencias = toSignal(this.servicio.gerencias(), { initialValue: [] });
  readonly empleados = signal<Pagina<Empleado> | null>(null);
  readonly aviso = signal<string | null>(null);
  readonly error = signal<string | null>(null);
  readonly errorAlta = signal<string | null>(null);
  readonly errorRest = signal<string | null>(null);
  readonly errores = signal<Record<string, string>>({});
  readonly enviando = signal(false);
  readonly procesando = signal<number | null>(null);
  readonly elegido = signal<Empleado | null>(null);
  idGerencia: number | null = null;
  texto = '';
  temporal = '';
  private pagina = 1;

  readonly form = this.fb.group({
    nombres: ['', Validators.required],
    apellidos: ['', Validators.required],
    id_gerencia: [0, Validators.min(1)],
    cargo: ['', Validators.required],
    correo: ['', [Validators.required, Validators.email]],
    password: ['', [Validators.required, Validators.pattern(PASSWORD)]],
  });

  ngOnInit(): void {
    this.cargar(1);
  }

  cargar(pagina: number): void {
    this.pagina = pagina;
    this.servicio.empleados(this.idGerencia, this.texto, pagina).subscribe({
      next: (e) => this.empleados.set(e),
      error: (e) => this.error.set(mensajeDeError(e, 'No se pudieron cargar los empleados.')),
    });
  }

  tono(emp: Empleado): string {
    if (emp.estado === 'Inactivo') return 'Agotada';
    return emp.bloqueado_por_intentos || emp.debe_cambiar_password ? 'Pendiente' : 'Activa';
  }

  textoEstado(emp: Empleado): string {
    if (emp.estado === 'Inactivo') return 'Bloqueado';
    if (emp.bloqueado_por_intentos) return 'Bloqueado 15 min por intentos';
    return emp.debe_cambiar_password ? 'Debe cambiar su contraseña' : 'Activo';
  }

  invalido(campo: keyof typeof this.form.controls): boolean {
    const c = this.form.controls[campo];
    return (c.invalid && c.touched) || !!this.errores()[campo];
  }

  abrirAlta(): void {
    this.form.reset();
    this.errores.set({});
    this.errorAlta.set(null);
    this.alta().nativeElement.showModal();
  }

  registrar(): void {
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      this.errorAlta.set('Completa todos los datos. La contraseña temporal debe tener al menos 8 caracteres, con letras y números.');
      return;
    }
    this.enviando.set(true);
    this.errorAlta.set(null);
    this.errores.set({});
    const datos = this.form.getRawValue();
    this.servicio.registrarEmpleado(datos).subscribe({
      next: (r) => {
        this.enviando.set(false);
        this.alta().nativeElement.close();
        this.aviso.set(`${datos.nombres} ${datos.apellidos} quedó registrado con el código ${r.codigo_empleado}. Deberá cambiar su contraseña al ingresar.`);
        this.cargar(this.pagina);
      },
      error: (e) => {
        this.enviando.set(false);
        this.errores.set(erroresPorCampo(e));
        this.errorAlta.set(mensajeDeError(e, 'No se pudo registrar al empleado.'));
      },
    });
  }

  abrirRestablecer(emp: Empleado): void {
    this.elegido.set(emp);
    this.temporal = '';
    this.errorRest.set(null);
    this.restablecerDialogo().nativeElement.showModal();
  }

  restablecer(emp: Empleado): void {
    if (!PASSWORD.test(this.temporal)) {
      this.errorRest.set('La contraseña temporal debe tener al menos 8 caracteres, con letras y números.');
      return;
    }
    this.enviando.set(true);
    this.servicio.restablecer(emp.id_usuario, this.temporal).subscribe({
      next: () => {
        this.enviando.set(false);
        this.restablecerDialogo().nativeElement.close();
        this.aviso.set(`Contraseña de ${emp.nombres} ${emp.apellidos} restablecida. Deberá cambiarla en su próximo ingreso.`);
        this.cargar(this.pagina);
      },
      error: (e) => {
        this.enviando.set(false);
        this.errorRest.set(mensajeDeError(e, 'No se pudo restablecer la contraseña.'));
      },
    });
  }

  cambiarEstado(emp: Empleado): void {
    const nuevo = emp.estado === 'Activo' ? 'Inactivo' : 'Activo';
    this.procesando.set(emp.id_usuario);
    this.aviso.set(null);
    this.error.set(null);
    this.servicio.cambiarEstado(emp.id_usuario, nuevo).subscribe({
      next: () => {
        this.procesando.set(null);
        this.aviso.set(
          nuevo === 'Inactivo'
            ? `Se bloqueó el acceso de ${emp.nombres} ${emp.apellidos}. Si tenía una sesión abierta, se cerrará en su próxima acción.`
            : `Se desbloqueó el acceso de ${emp.nombres} ${emp.apellidos}.`,
        );
        this.cargar(this.pagina);
      },
      error: (e) => {
        this.procesando.set(null);
        this.error.set(mensajeDeError(e, 'No se pudo cambiar el acceso.'));
      },
    });
  }
}
