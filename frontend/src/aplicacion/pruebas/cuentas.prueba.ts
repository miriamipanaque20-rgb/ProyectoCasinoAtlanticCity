import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { UrlTree, provideRouter } from '@angular/router';
import { UsuarioSesion } from '../modelos/autenticacion';
import { requiereAdmin, requiereSesion, requiereVista } from '../sesion/permisos';
import { SesionServicio } from '../sesion/sesion.servicio';
import { AuditoriaAdministracion } from '../modulos/administracion/paginas/auditoria';
import { EmpleadosAdministracion } from '../modulos/administracion/paginas/empleados';
import { AvisoConsentimiento } from '../modulos/cliente/componentes/aviso-consentimiento';
import { MisDatos } from '../modulos/cliente/paginas/mis-datos';
import { CambiarContrasena } from '../modulos/cuenta/cambiar-contrasena';
import { NuevoCliente } from '../modulos/servicio-cliente/paginas/nuevo-cliente';

function configurar(usuario: Partial<UsuarioSesion> = {}) {
  sessionStorage.clear();
  TestBed.configureTestingModule({ providers: [provideRouter([]), provideHttpClient(), provideHttpClientTesting()] });
  TestBed.inject(SesionServicio).iniciar({
    access_token: 't',
    token_type: 'bearer',
    expira_en: new Date(Date.now() + 3_600_000).toISOString(),
    usuario: { id_usuario: 2, rol: 'Cliente', nombre: 'Carlos', vista: 'cliente', ...usuario } as UsuarioSesion,
  });
  return TestBed.inject(HttpTestingController);
}

describe('Guards con cambio obligatorio de contraseña', () => {
  const ejecutar = (guard: ReturnType<typeof requiereVista>) =>
    TestBed.runInInjectionContext(() => guard({} as never, [] as never, {} as never));

  it('lleva a cambiar la contraseña antes de entrar a cualquier módulo', () => {
    configurar({ cambio_obligatorio: true });
    expect((ejecutar(requiereVista('cliente')) as UrlTree).toString()).toBe('/cuenta/contrasena');
    expect(ejecutar(requiereSesion)).toBe(true);
  });

  it('administración: solo el Administrador', () => {
    configurar();
    expect((ejecutar(requiereAdmin) as UrlTree).toString()).toBe('/cliente/inicio');
    TestBed.resetTestingModule();
    configurar({ rol: 'Administrador', vista: 'servicio-cliente' });
    expect(ejecutar(requiereAdmin)).toBe(true);
  });
});

describe('CambiarContrasena', () => {
  it('cambia la contraseña y quita la obligación de la sesión', () => {
    const http = configurar({ cambio_obligatorio: true });
    const fixture = TestBed.createComponent(CambiarContrasena);
    fixture.detectChanges();
    expect(fixture.nativeElement.textContent).toContain('Crea tu contraseña');
    const comp = fixture.componentInstance;
    comp.form.setValue({ actual: 'Temporal2026', nueva: 'Propia2026', confirmar: 'Otra2026' });
    comp.guardar();
    http.expectNone('/api/v1/auth/cambiar-contrasena');
    expect(comp.form.hasError('noCoinciden')).toBe(true);

    comp.form.setValue({ actual: 'Temporal2026', nueva: 'Propia2026', confirmar: 'Propia2026' });
    comp.guardar();
    const req = http.expectOne('/api/v1/auth/cambiar-contrasena');
    expect(req.request.body).toEqual({ actual: 'Temporal2026', nueva: 'Propia2026' });
    req.flush(null, { status: 204, statusText: '' });
    expect(TestBed.inject(SesionServicio).usuario()?.cambio_obligatorio).toBe(false);
    expect(comp.exito()).toBe(true);
  });

  it('muestra el motivo si la contraseña actual es incorrecta', () => {
    const http = configurar();
    const comp = TestBed.createComponent(CambiarContrasena).componentInstance;
    comp.form.setValue({ actual: 'mala', nueva: 'Propia2026', confirmar: 'Propia2026' });
    comp.guardar();
    http
      .expectOne('/api/v1/auth/cambiar-contrasena')
      .flush({ detail: 'La contraseña actual no es correcta', codigo: 0 }, { status: 422, statusText: '' });
    expect(comp.error()).toBe('La contraseña actual no es correcta');
  });
});

describe('Cliente: consentimiento y Mis datos', () => {
  it('acepta el consentimiento y lo quita de la sesión', () => {
    const http = configurar({ requiere_consentimiento: true });
    const fixture = TestBed.createComponent(AvisoConsentimiento);
    const dialogo = (fixture.nativeElement as HTMLElement).querySelector('dialog') as HTMLDialogElement;
    dialogo.showModal = vi.fn();
    dialogo.close = vi.fn();
    fixture.detectChanges();
    expect(dialogo.textContent).toContain('Ley N.° 29733');
    fixture.componentInstance.aceptar();
    http.expectOne('/api/v1/mi/consentimiento').flush(null, { status: 204, statusText: '' });
    expect(TestBed.inject(SesionServicio).usuario()?.requiere_consentimiento).toBe(false);
  });

  it('Mis datos guarda teléfono y correo', () => {
    const http = configurar();
    const fixture = TestBed.createComponent(MisDatos);
    fixture.detectChanges();
    const perfil = { id_cliente: 1, nombres: 'Carlos', apellidos: 'Ramirez', dni: '74125896', telefono: '987654321',
      correo: 'cliente1@atlanticcity.pe', fecha_registro: '2026-01-15' };
    http.expectOne('/api/v1/mi/inicio').flush({ perfil, ultimos_movimientos: [], promociones: [] });
    const comp = fixture.componentInstance;
    comp.form.setValue({ telefono: '999111222', correo: 'nuevo@correo.pe' });
    comp.guardar();
    const req = http.expectOne('/api/v1/mi/datos');
    expect(req.request.method).toBe('PUT');
    expect(req.request.body).toEqual({ telefono: '999111222', correo: 'nuevo@correo.pe' });
    req.flush({ ...perfil, telefono: '999111222' });
    expect(comp.aviso()).toBe('Datos actualizados.');
  });
});

describe('NuevoCliente', () => {
  it('no registra sin el consentimiento del cliente', () => {
    const http = configurar({ rol: 'Empleado', vista: 'servicio-cliente' });
    const comp = TestBed.createComponent(NuevoCliente).componentInstance;
    comp.form.patchValue({ dni: '70000001', nombres: 'Ana', apellidos: 'Prueba', telefono: '999000111',
      correo: 'ana@correo.pe', password: 'Clave2026' });
    comp.registrar();
    http.expectNone('/api/v1/clientes');
    comp.form.patchValue({ consentimiento: true });
    comp.registrar();
    expect(http.expectOne('/api/v1/clientes').request.body.consentimiento).toBe(true);
  });
});

describe('Administración', () => {
  const EMPLEADO = { id_empleado: 3, codigo_empleado: 'EMP003', nombres: 'Diego', apellidos: 'Ramos', cargo: 'Analista',
    id_gerencia: 2, gerencia: 'Marketing', id_usuario: 6, correo: 'empleado3@atlanticcity.pe', estado: 'Activo',
    bloqueado_por_intentos: false, debe_cambiar_password: false };

  function empleados() {
    const http = configurar({ rol: 'Administrador', vista: 'servicio-cliente' });
    const fixture = TestBed.createComponent(EmpleadosAdministracion);
    const el = fixture.nativeElement as HTMLElement;
    el.querySelectorAll('dialog').forEach((d) => {
      (d as HTMLDialogElement).showModal = vi.fn();
      (d as HTMLDialogElement).close = vi.fn();
    });
    fixture.detectChanges();
    http.expectOne('/api/v1/catalogos/gerencias').flush([{ id_gerencia: 2, nombre: 'Marketing' }]);
    http.expectOne((r) => r.url === '/api/v1/admin/empleados').flush({ items: [EMPLEADO], total: 1, pagina: 1, tamano: 20 });
    fixture.detectChanges();
    return { http, fixture };
  }

  it('lista empleados y registra uno nuevo', () => {
    const { http, fixture } = empleados();
    expect(fixture.nativeElement.querySelector('tbody')?.textContent).toContain('EMP003');
    const comp = fixture.componentInstance;
    comp.form.setValue({ nombres: 'Paula', apellidos: 'Nuevo', id_gerencia: 2, cargo: 'Analista',
      correo: 'paula@atlanticcity.pe', password: 'Temporal2026' });
    comp.registrar();
    http.expectOne((r) => r.url === '/api/v1/admin/empleados' && r.method === 'POST')
      .flush({ id_empleado: 6, codigo_empleado: 'EMP006', id_usuario: 9 });
    expect(comp.aviso()).toContain('EMP006');
    http.expectOne((r) => r.url === '/api/v1/admin/empleados' && r.method === 'GET').flush({ items: [], total: 0, pagina: 1, tamano: 20 });
  });

  it('bloquea el acceso de un empleado', () => {
    const { http, fixture } = empleados();
    fixture.componentInstance.cambiarEstado(EMPLEADO as never);
    const req = http.expectOne('/api/v1/admin/usuarios/6/estado');
    expect(req.request.body).toEqual({ estado: 'Inactivo' });
    req.flush({ id_usuario: 6, estado: 'Inactivo', rol: 'Empleado' });
    expect(fixture.componentInstance.aviso()).toContain('Se bloqueó el acceso de Diego Ramos');
    http.expectOne((r) => r.url === '/api/v1/admin/empleados').flush({ items: [], total: 0, pagina: 1, tamano: 20 });
  });

  it('la bitácora filtra por acción', () => {
    const http = configurar({ rol: 'Administrador', vista: 'servicio-cliente' });
    const fixture = TestBed.createComponent(AuditoriaAdministracion);
    fixture.detectChanges();
    http.expectOne('/api/v1/admin/auditoria/acciones').flush(['Exportación de clientes']);
    http.expectOne((r) => r.url === '/api/v1/admin/auditoria').flush({
      items: [{ id_auditoria: 1, fecha: '2026-11-19T10:00:00', id_usuario: 4, actor: 'Jorge Mendoza (Operaciones)',
        accion: 'Exportación de clientes', entidad: 'Archivo', id_entidad: 'clientes.csv', detalle: 'DNI y teléfono enmascarados' }],
      total: 1, pagina: 1, tamano: 20,
    });
    fixture.detectChanges();
    expect(fixture.nativeElement.textContent).toContain('Jorge Mendoza (Operaciones)');
    const comp = fixture.componentInstance;
    comp.filtros = { desde: '2026-11-01', hasta: '', accion: 'Exportación de clientes', texto: '' };
    comp.cargar(1);
    const req = http.expectOne((r) => r.url === '/api/v1/admin/auditoria');
    expect(req.request.params.get('accion')).toBe('Exportación de clientes');
    expect(req.request.params.get('desde')).toBe('2026-11-01');
    expect(req.request.params.has('hasta')).toBe(false);
  });
});
