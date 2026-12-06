import { Injectable, computed, signal } from '@angular/core';
import { SesionOut, UsuarioSesion, Vista } from '../modelos/autenticacion';

const CLAVE = 'ac.sesion';

interface SesionGuardada {
  token: string;
  expiraEn: string;
  usuario: UsuarioSesion;
}

/** Ruta de inicio de cada vista después del ingreso. */
export const RUTA_INICIO: Record<Vista, string> = {
  cliente: '/cliente/inicio',
  'servicio-cliente': '/servicio-cliente/resumen',
  marketing: '/marketing/resumen',
  'desarrollo-negocios': '/reportes/clientes-activos',
  automatizacion: '/automatizacion/archivos',
  gerencia: '/gerencia',
};

/**
 * Sesión del usuario. Se guarda en sessionStorage: se pierde al cerrar la pestaña y
 * nunca persiste más allá de su expiración (60 minutos).
 */
@Injectable({ providedIn: 'root' })
export class SesionServicio {
  private readonly sesion = signal<SesionGuardada | null>(this.leer());

  readonly usuario = computed(() => this.sesion()?.usuario ?? null);
  readonly activa = computed(() => this.sesion() !== null);

  token(): string | null {
    const s = this.sesion();
    if (!s) return null;
    if (new Date(s.expiraEn).getTime() <= Date.now()) {
      this.cerrar();
      return null;
    }
    return s.token;
  }

  iniciar(respuesta: SesionOut): void {
    const s: SesionGuardada = {
      token: respuesta.access_token,
      expiraEn: respuesta.expira_en,
      usuario: respuesta.usuario,
    };
    try {
      sessionStorage.setItem(CLAVE, JSON.stringify(s));
    } catch {
      // Sin almacenamiento disponible: la sesión vive solo en memoria
    }
    this.sesion.set(s);
  }

  cerrar(): void {
    try {
      sessionStorage.removeItem(CLAVE);
    } catch {
      // nada que limpiar
    }
    this.sesion.set(null);
  }

  /** Actualiza datos de la sesión guardada (por ejemplo, tras cambiar la contraseña o aceptar el consentimiento). */
  actualizarUsuario(cambios: Partial<UsuarioSesion>): void {
    const s = this.sesion();
    if (!s) return;
    const nueva: SesionGuardada = { ...s, usuario: { ...s.usuario, ...cambios } };
    try {
      sessionStorage.setItem(CLAVE, JSON.stringify(nueva));
    } catch {
      // Sin almacenamiento disponible: la sesión vive solo en memoria
    }
    this.sesion.set(nueva);
  }

  rutaInicio(): string {
    const u = this.usuario();
    return u ? RUTA_INICIO[u.vista] : '/ingreso';
  }

  private leer(): SesionGuardada | null {
    try {
      const texto = sessionStorage.getItem(CLAVE);
      if (!texto) return null;
      const s = JSON.parse(texto) as SesionGuardada;
      return new Date(s.expiraEn).getTime() > Date.now() ? s : null;
    } catch {
      return null;
    }
  }
}
