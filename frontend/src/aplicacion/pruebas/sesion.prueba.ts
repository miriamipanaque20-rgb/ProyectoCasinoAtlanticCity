import { HttpClient, provideHttpClient, withInterceptors } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { Router, UrlTree, provideRouter } from '@angular/router';
import { SesionOut } from '../modelos/autenticacion';
import { requiereVista, soloSinSesion } from '../sesion/permisos';
import { SesionServicio } from '../sesion/sesion.servicio';
import { agregarToken } from '../sesion/agregar-token';

function sesion(vista: 'cliente' | 'servicio-cliente' | 'gerencia', minutos = 60): SesionOut {
  return {
    access_token: 'token-de-prueba',
    token_type: 'bearer',
    expira_en: new Date(Date.now() + minutos * 60_000).toISOString(),
    usuario: { id_usuario: 2, rol: 'Cliente', nombre: 'Carlos Ramirez', vista },
  };
}

describe('SesionServicio', () => {
  beforeEach(() => sessionStorage.clear());

  it('inicia, guarda y cierra la sesión', () => {
    const s = TestBed.inject(SesionServicio);
    s.iniciar(sesion('cliente'));
    expect(s.activa()).toBe(true);
    expect(s.token()).toBe('token-de-prueba');
    expect(s.rutaInicio()).toBe('/cliente/inicio');
    expect(sessionStorage.getItem('ac.sesion')).toContain('token-de-prueba');
    s.cerrar();
    expect(s.activa()).toBe(false);
    expect(sessionStorage.getItem('ac.sesion')).toBeNull();
  });

  it('descarta una sesión expirada', () => {
    const s = TestBed.inject(SesionServicio);
    s.iniciar(sesion('cliente', -1));
    expect(s.token()).toBeNull();
    expect(s.activa()).toBe(false);
  });
});

describe('agregarToken', () => {
  let http: HttpClient;
  let backend: HttpTestingController;
  let sesionServicio: SesionServicio;
  let router: Router;

  beforeEach(() => {
    sessionStorage.clear();
    TestBed.configureTestingModule({
      providers: [
        provideRouter([]),
        provideHttpClient(withInterceptors([agregarToken])),
        provideHttpClientTesting(),
      ],
    });
    http = TestBed.inject(HttpClient);
    backend = TestBed.inject(HttpTestingController);
    sesionServicio = TestBed.inject(SesionServicio);
    router = TestBed.inject(Router);
    sesionServicio.iniciar(sesion('cliente'));
  });

  it('agrega el token a las rutas protegidas', () => {
    http.get('/api/v1/mi/inicio').subscribe();
    expect(backend.expectOne('/api/v1/mi/inicio').request.headers.get('Authorization')).toBe(
      'Bearer token-de-prueba',
    );
  });

  it('envía el token al cambio de contraseña aunque esté bajo /auth', () => {
    http.post('/api/v1/auth/cambiar-contrasena', {}).subscribe();
    expect(backend.expectOne('/api/v1/auth/cambiar-contrasena').request.headers.get('Authorization')).toBe(
      'Bearer token-de-prueba',
    );
  });

  it('no envía el token al ingreso', () => {
    http.post('/api/v1/auth/login-cliente', {}).subscribe();
    expect(backend.expectOne('/api/v1/auth/login-cliente').request.headers.has('Authorization')).toBe(false);
  });

  it('ante un 401 cierra la sesión y lleva al ingreso', () => {
    const navegar = vi.spyOn(router, 'navigate').mockResolvedValue(true);
    http.get('/api/v1/mi/inicio').subscribe({ error: () => undefined });
    backend.expectOne('/api/v1/mi/inicio').flush({ detail: 'La sesión expiró' }, { status: 401, statusText: '' });
    expect(sesionServicio.activa()).toBe(false);
    expect(navegar).toHaveBeenCalledWith(['/ingreso'], { queryParams: { motivo: 'sesion' } });
  });

  it('un 401 del ingreso no cierra nada ni redirige', () => {
    const navegar = vi.spyOn(router, 'navigate');
    http.post('/api/v1/auth/login-cliente', {}).subscribe({ error: () => undefined });
    backend.expectOne('/api/v1/auth/login-cliente').flush({ detail: 'x' }, { status: 401, statusText: '' });
    expect(navegar).not.toHaveBeenCalled();
  });
});

describe('guards', () => {
  beforeEach(() => {
    sessionStorage.clear();
    TestBed.configureTestingModule({ providers: [provideRouter([])] });
  });

  const ejecutar = (guard: ReturnType<typeof requiereVista>) =>
    TestBed.runInInjectionContext(() => guard({} as never, [] as never, {} as never));

  it('sin sesión lleva al ingreso', () => {
    const r = ejecutar(requiereVista('cliente')) as UrlTree;
    expect(r.toString()).toBe('/ingreso');
  });

  it('con la vista correcta deja pasar', () => {
    TestBed.inject(SesionServicio).iniciar(sesion('cliente'));
    expect(ejecutar(requiereVista('cliente'))).toBe(true);
  });

  it('con otra vista lleva al inicio de su perfil', () => {
    TestBed.inject(SesionServicio).iniciar(sesion('gerencia'));
    expect((ejecutar(requiereVista('servicio-cliente')) as UrlTree).toString()).toBe('/gerencia');
  });

  it('el ingreso con sesión activa lleva al inicio', () => {
    TestBed.inject(SesionServicio).iniciar(sesion('servicio-cliente'));
    expect((ejecutar(soloSinSesion) as UrlTree).toString()).toBe('/servicio-cliente/resumen');
  });
});
