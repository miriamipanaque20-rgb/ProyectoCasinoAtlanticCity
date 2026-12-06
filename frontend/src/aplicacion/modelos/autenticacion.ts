// Coinciden con backend/aplicacion/esquemas/autenticacion.py

export type Rol = 'Cliente' | 'Empleado' | 'Administrador';
export type Vista = 'cliente' | 'servicio-cliente' | 'marketing' | 'desarrollo-negocios' | 'automatizacion' | 'gerencia';

export interface UsuarioSesion {
  id_usuario: number;
  rol: Rol;
  nombre: string;
  vista: Vista;
  id_cliente?: number | null;
  id_empleado?: number | null;
  id_gerencia?: number | null;
  gerencia?: string | null;
  /** Contraseña asignada por otra persona: debe cambiarla antes de seguir (requisito `autenticacion`). */
  cambio_obligatorio?: boolean;
  /** Cliente sin consentimiento de datos personales: debe aceptarlo al ingresar (requisito `proteccion-datos`). */
  requiere_consentimiento?: boolean;
}

export interface SesionOut {
  access_token: string;
  token_type: 'bearer';
  expira_en: string;
  usuario: UsuarioSesion;
}

export interface Gerencia {
  id_gerencia: number;
  nombre: string;
}

/** Forma de los errores del backend (negocio y validación). */
export interface ErrorApi {
  detail: string;
  codigo?: number;
  errores?: { campo: string; mensaje: string }[];
}
