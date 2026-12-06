import { HttpErrorResponse, HttpInterceptorFn } from '@angular/common/http';
import { inject } from '@angular/core';
import { Router } from '@angular/router';
import { catchError, throwError } from 'rxjs';
import { SesionServicio } from './sesion.servicio';

// Solo el ingreso es público: cambiar la contraseña (/auth/cambiar-contrasena) necesita la sesión
const RUTAS_PUBLICAS = ['/api/v1/auth/login-', '/api/v1/catalogos/gerencias'];

/**
 * Agrega el token a las peticiones de la API y, si el backend responde 401 en una ruta
 * protegida (sesión expirada o usuario desactivado), cierra la sesión y lleva al ingreso.
 */
export const agregarToken: HttpInterceptorFn = (req, next) => {
  const sesion = inject(SesionServicio);
  const router = inject(Router);
  const publica = RUTAS_PUBLICAS.some((r) => req.url.startsWith(r));
  const token = publica ? null : sesion.token();

  const peticion = token ? req.clone({ setHeaders: { Authorization: `Bearer ${token}` } }) : req;

  return next(peticion).pipe(
    catchError((error: unknown) => {
      if (!publica && error instanceof HttpErrorResponse && error.status === 401) {
        sesion.cerrar();
        router.navigate(['/ingreso'], { queryParams: { motivo: 'sesion' } });
      }
      return throwError(() => error);
    }),
  );
};
