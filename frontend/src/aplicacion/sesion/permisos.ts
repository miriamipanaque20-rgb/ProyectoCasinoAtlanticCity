import { inject } from '@angular/core';
import { CanMatchFn, Router } from '@angular/router';
import { Vista } from '../modelos/autenticacion';
import { SesionServicio } from './sesion.servicio';

/** Permite la ruta solo si hay sesión y su vista está entre las indicadas. */
export function requiereVista(...vistas: Vista[]): CanMatchFn {
  return () => {
    const sesion = inject(SesionServicio);
    const router = inject(Router);
    const usuario = sesion.usuario();
    if (!usuario || !sesion.token()) {
      return router.createUrlTree(['/ingreso']);
    }
    if (usuario.cambio_obligatorio) return router.createUrlTree([RUTA_CAMBIO_CONTRASENA]);
    if (!vistas.includes(usuario.vista)) {
      return router.createUrlTree([sesion.rutaInicio()]);
    }
    return true;
  };
}

/** Ruta a la que lleva una contraseña temporal (requisito `autenticacion`, cambio obligatorio). */
export const RUTA_CAMBIO_CONTRASENA = '/cuenta/contrasena';

/** Cualquier usuario con sesión (por ejemplo, para cambiar su contraseña). */
export const requiereSesion: CanMatchFn = () => {
  const sesion = inject(SesionServicio);
  return sesion.usuario() && sesion.token() ? true : inject(Router).createUrlTree(['/ingreso']);
};

/** Marketing o Administrador (el Administrador accede a todo el sistema). */
export const requiereMarketing: CanMatchFn = () => {
  const sesion = inject(SesionServicio);
  const router = inject(Router);
  const usuario = sesion.usuario();
  if (!usuario || !sesion.token()) return router.createUrlTree(['/ingreso']);
  if (usuario.cambio_obligatorio) return router.createUrlTree([RUTA_CAMBIO_CONTRASENA]);
  return usuario.vista === 'marketing' || usuario.rol === 'Administrador'
    ? true
    : router.createUrlTree([sesion.rutaInicio()]);
};

/** Las vistas indicadas o el Administrador (que accede a todo el sistema). */
export function requiereVistaOAdmin(...vistas: Vista[]): CanMatchFn {
  return () => {
    const sesion = inject(SesionServicio);
    const router = inject(Router);
    const usuario = sesion.usuario();
    if (!usuario || !sesion.token()) return router.createUrlTree(['/ingreso']);
    if (usuario.cambio_obligatorio) return router.createUrlTree([RUTA_CAMBIO_CONTRASENA]);
    return vistas.includes(usuario.vista) || usuario.rol === 'Administrador'
      ? true
      : router.createUrlTree([sesion.rutaInicio()]);
  };
}

/** Reportes (RF05): Desarrollo de Negocios, Marketing y Administrador. */
export const requiereReportes = requiereVistaOAdmin('desarrollo-negocios', 'marketing');

/** Importación y exportación CSV (RF06): Operaciones, TI y Administrador. */
export const requiereAutomatizacion = requiereVistaOAdmin('automatizacion');

/** Administración (empleados y bitácora): solo el Administrador. */
export const requiereAdmin = requiereVistaOAdmin();

/** Si ya hay sesión, el ingreso lleva directo al inicio del usuario. */
export const soloSinSesion: CanMatchFn = () => {
  const sesion = inject(SesionServicio);
  return sesion.usuario() && sesion.token() ? inject(Router).createUrlTree([sesion.rutaInicio()]) : true;
};
