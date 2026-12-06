import { Component, OnInit, inject, input, signal } from '@angular/core';
import { NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { Router } from '@angular/router';
import { mensajeDeError } from '../../servicios/errores';
import { AutenticacionServicio } from '../../servicios/autenticacion';
import { Gerencia } from '../../modelos/autenticacion';
import { SesionServicio } from '../../sesion/sesion.servicio';

@Component({
  selector: 'app-ingreso',
  imports: [ReactiveFormsModule],
  templateUrl: './ingreso.html',
  styleUrl: './ingreso.scss',
})
export class Ingreso implements OnInit {
  private readonly auth = inject(AutenticacionServicio);
  private readonly sesion = inject(SesionServicio);
  private readonly router = inject(Router);
  private readonly fb = inject(NonNullableFormBuilder);

  /** ?motivo=sesion cuando el usuario llega por sesión expirada. */
  readonly motivo = input<string>();

  readonly gerencias = signal<Gerencia[]>([]);
  readonly errorCliente = signal<string | null>(null);
  readonly errorEmpleado = signal<string | null>(null);
  readonly enviandoCliente = signal(false);
  readonly enviandoEmpleado = signal(false);

  readonly formCliente = this.fb.group({
    correo: ['', [Validators.required, Validators.email]],
    password: ['', Validators.required],
  });

  readonly formEmpleado = this.fb.group({
    id_gerencia: [0, Validators.min(1)],
    codigo: ['', Validators.required],
    password: ['', Validators.required],
  });

  ngOnInit(): void {
    this.auth.gerencias().subscribe({
      next: (g) => this.gerencias.set(g),
      error: (e) => this.errorEmpleado.set(mensajeDeError(e, 'No se pudo cargar la lista de gerencias.')),
    });
  }

  ingresarCliente(): void {
    if (this.formCliente.invalid) {
      this.formCliente.markAllAsTouched();
      return;
    }
    const { correo, password } = this.formCliente.getRawValue();
    this.errorCliente.set(null);
    this.enviandoCliente.set(true);
    this.auth.ingresarCliente(correo, password).subscribe({
      next: () => this.router.navigateByUrl(this.sesion.rutaInicio()),
      error: (e) => {
        this.enviandoCliente.set(false);
        this.errorCliente.set(mensajeDeError(e));
      },
    });
  }

  ingresarEmpleado(): void {
    if (this.formEmpleado.invalid) {
      this.formEmpleado.markAllAsTouched();
      return;
    }
    const { id_gerencia, codigo, password } = this.formEmpleado.getRawValue();
    this.errorEmpleado.set(null);
    this.enviandoEmpleado.set(true);
    this.auth.ingresarEmpleado(id_gerencia, codigo, password).subscribe({
      next: () => this.router.navigateByUrl(this.sesion.rutaInicio()),
      error: (e) => {
        this.enviandoEmpleado.set(false);
        this.errorEmpleado.set(mensajeDeError(e));
      },
    });
  }

  invalido(form: 'cliente' | 'empleado', campo: string): boolean {
    const control = form === 'cliente' ? this.formCliente.get(campo) : this.formEmpleado.get(campo);
    return !!control && control.invalid && control.touched;
  }
}
