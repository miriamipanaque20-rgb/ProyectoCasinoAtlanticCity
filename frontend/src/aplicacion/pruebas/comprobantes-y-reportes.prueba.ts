import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { UrlTree, provideRouter } from '@angular/router';
import { ClienteActivo } from '../modelos/reportes-e-importacion';
import { ClientePerfil } from '../modelos/portal';
import { requiereAutomatizacion, requiereReportes } from '../sesion/permisos';
import { SesionServicio } from '../sesion/sesion.servicio';
import { ArchivosAutomatizacion, validarCsv } from '../modulos/automatizacion/paginas/archivos';
import { ClientesActivos } from '../modulos/reportes/paginas/clientes-activos';
import { PerfilCliente } from '../modulos/servicio-cliente/paginas/perfil-cliente';

function configurar(rol: 'Empleado' | 'Administrador' = 'Empleado', vista = 'servicio-cliente', gerencia = 'Servicio al Cliente') {
  sessionStorage.clear();
  TestBed.configureTestingModule({ providers: [provideRouter([]), provideHttpClient(), provideHttpClientTesting()] });
  TestBed.inject(SesionServicio).iniciar({
    access_token: 't',
    token_type: 'bearer',
    expira_en: new Date(Date.now() + 3_600_000).toISOString(),
    usuario: { id_usuario: 5, rol, nombre: 'Ana', vista: vista as never, gerencia },
  });
  return TestBed.inject(HttpTestingController);
}

const PERFIL: ClientePerfil = {
  id_cliente: 7, dni: '****1222', nombres: 'Rosa', apellidos: 'Vega', telefono: '****1222', correo: 'rosa@correo.pe',
  fecha_registro: '2026-11-19', estado: 'Activo', segmento: 'Bronce', saldo: 100,
  id_referente: null, dni_referente: null, nombre_referente: null,
};

describe('PerfilCliente: comprobantes y acceso', () => {
  function crear(http: HttpTestingController, perfil: ClientePerfil) {
    const fixture = TestBed.createComponent(PerfilCliente);
    fixture.componentRef.setInput('id', 7);
    fixture.detectChanges();
    http.expectOne('/api/v1/catalogos/juegos').flush([]);
    http.expectOne('/api/v1/clientes/7').flush(perfil);
    http.expectOne((r) => r.url === '/api/v1/clientes/7/visitas').flush({ items: [], total: 0, pagina: 1, tamano: 5 });
    http.expectOne((r) => r.url === '/api/v1/clientes/7/casos').flush({ items: [], total: 0, pagina: 1, tamano: 5 });
    http.expectOne('/api/v1/clientes/7/comprobantes').flush([
      { id_comprobante: 1, tipo: 'Boleta', numero: 'B001-000123', fecha_emision: '2026-11-19', total: '255.90', puntos: 25 },
    ]);
    fixture.detectChanges();
    return fixture;
  }

  it('lista los comprobantes y registra uno nuevo con su vista previa de puntos', () => {
    const http = configurar();
    const fixture = crear(http, PERFIL);
    const el: HTMLElement = fixture.nativeElement;
    expect(el.textContent).toContain('Boleta B001-000123');
    expect(el.textContent).toContain('+25');

    const comp = fixture.componentInstance;
    comp.comprobante.patchValue({ numero: 'b001-9', total: 99.9 });
    fixture.detectChanges();
    expect(comp.puntosPorAbonar()).toBe(9);
    expect(el.textContent).toContain('Abonará 9 puntos.');

    comp.registrarComprobante();
    const req = http.expectOne('/api/v1/clientes/7/comprobantes');
    expect(req.request.body).toEqual({ tipo: 'Boleta', numero: 'B001-9', fecha_emision: comp.hoy, total: 99.9 });
    req.flush({ id_comprobante: 2, puntos: 9, saldo: 109 });
    expect(comp.aviso()).toBe('Comprobante B001-9 registrado: +9 puntos. Nuevo saldo: 109 pts.');
  });

  it('no envía un comprobante con número inválido, total 0 o fecha futura', () => {
    const http = configurar();
    const comp = crear(http, PERFIL).componentInstance;
    comp.comprobante.patchValue({ numero: 'B1-12', total: 10 });
    comp.registrarComprobante();
    comp.comprobante.patchValue({ numero: 'B001-1', total: 0 });
    comp.registrarComprobante();
    comp.comprobante.patchValue({ total: 10, fecha_emision: '2999-01-01' });
    comp.registrarComprobante();
    http.expectNone('/api/v1/clientes/7/comprobantes');
    expect(comp.fechaFutura()).toBe(true);
  });

  it('ofrece dar acceso solo a un cliente Inactivo', () => {
    const http = configurar();
    const activo = crear(http, PERFIL);
    expect(activo.nativeElement.textContent).not.toContain('Dar acceso');
    TestBed.resetTestingModule();

    const http2 = configurar();
    const fixture = crear(http2, { ...PERFIL, estado: 'Inactivo' });
    expect(fixture.nativeElement.textContent).toContain('Este cliente aún no tiene acceso al portal');
    const comp = fixture.componentInstance;
    comp.acceso.setValue({ password: 'corta' });
    comp.darAcceso();
    http2.expectNone('/api/v1/clientes/7/activar');

    comp.acceso.setValue({ password: 'Sala2026' });
    comp.darAcceso();
    http2.expectOne('/api/v1/clientes/7/activar').flush({ ...PERFIL, estado: 'Activo' });
    fixture.detectChanges();
    expect(fixture.nativeElement.textContent).not.toContain('Dar acceso');
    expect(comp.aviso()).toContain('Acceso activado');
  });
});

describe('ArchivosAutomatizacion', () => {
  const csv = (nombre: string, contenido = 'dni,nombres,apellidos,telefono,correo\n') =>
    new File([contenido], nombre, { type: 'text/csv' });

  it('valida el archivo antes de enviarlo', () => {
    expect(validarCsv(null)).toBe('Elige un archivo CSV.');
    expect(validarCsv(csv('datos.xlsx'))).toBe('«datos.xlsx» no es un archivo CSV.');
    expect(validarCsv(new File([new Uint8Array(1024 * 1024 + 1)], 'grande.csv'))).toBe('«grande.csv» supera el límite de 1 MB.');
    expect(validarCsv(csv('ok.csv'))).toBeNull();
  });

  it('importa y muestra el resumen con las filas rechazadas', () => {
    const http = configurar('Empleado', 'automatizacion', 'Operaciones');
    const fixture = TestBed.createComponent(ArchivosAutomatizacion);
    fixture.detectChanges();
    const comp = fixture.componentInstance;
    comp.archivo.set(csv('inscripciones.csv'));
    comp.importar();
    const req = http.expectOne('/api/v1/automatizacion/importaciones');
    expect((req.request.body as FormData).get('archivo')).toBeInstanceOf(File);
    req.flush({
      filas_leidas: 10, creados: 6, actualizados: 2, rechazados: 2,
      errores: [
        { fila: 4, dni: '40999888', motivo: 'Ese correo ya está registrado' },
        { fila: 7, dni: '40111222', motivo: 'El DNI está repetido en el archivo' },
      ],
    });
    fixture.detectChanges();
    const texto = fixture.nativeElement.textContent as string;
    expect(texto).toContain('Resultado de la importación');
    expect(texto).toContain('Ese correo ya está registrado');
    expect(texto).toContain('El DNI está repetido en el archivo');
    expect(texto).toContain('DNI y teléfono enmascarados.');
  });

  it('muestra el motivo cuando el archivo se rechaza completo', () => {
    const http = configurar('Administrador', 'servicio-cliente', '');
    const fixture = TestBed.createComponent(ArchivosAutomatizacion);
    fixture.detectChanges();
    expect(fixture.nativeElement.textContent).toContain('Incluye DNI y teléfono completos.');
    fixture.componentInstance.archivo.set(csv('c.csv'));
    fixture.componentInstance.importar();
    http
      .expectOne('/api/v1/automatizacion/importaciones')
      .flush({ detail: 'Falta la columna telefono', codigo: 0 }, { status: 422, statusText: '' });
    expect(fixture.componentInstance.errorImportacion()).toBe('Falta la columna telefono');
  });
});

describe('ClientesActivos', () => {
  const FILA: ClienteActivo = {
    posicion: 1, id_cliente: 1, nombres: 'Carlos', apellidos: 'Ramirez', id_segmento: 3, segmento: 'Oro',
    visitas: 12, puntos: 500, id_juego: 1, juego: 'Ruleta',
  };

  function crear(http: HttpTestingController, fila: ClienteActivo) {
    const fixture = TestBed.createComponent(ClientesActivos);
    fixture.detectChanges();
    http.expectOne('/api/v1/catalogos/juegos').flush([{ id_juego: 1, nombre: 'Ruleta', descripcion: null }]);
    const req = http.expectOne((r) => r.url === '/api/v1/reportes/clientes-activos');
    req.flush({ items: [fila], total: 1, pagina: 1, tamano: 20 });
    fixture.detectChanges();
    return { fixture, req };
  }

  it('Desarrollo de Negocios ve el ranking sin la columna de gasto, con los últimos 90 días por defecto', () => {
    const http = configurar('Empleado', 'desarrollo-negocios', 'Desarrollo de Negocios');
    const { fixture, req } = crear(http, FILA);
    expect(req.request.params.get('hasta')).toBe(fixture.componentInstance.hoy);
    expect(req.request.params.has('id_segmento')).toBe(false);
    const el: HTMLElement = fixture.nativeElement;
    expect(el.querySelector('tbody')?.textContent).toContain('Ruleta');
    expect(el.querySelector('thead')?.textContent).not.toContain('Gasto');
  });

  it('el Administrador ve el gasto', () => {
    const http = configurar('Administrador', 'servicio-cliente', '');
    const { fixture } = crear(http, { ...FILA, gasto: '255.90' });
    expect(fixture.nativeElement.querySelector('thead')?.textContent).toContain('Gasto');
    expect(fixture.nativeElement.querySelector('tbody')?.textContent).toContain('S/ 255.90');
  });

  it('no consulta con un periodo invertido o mayor a 366 días, y aplica los filtros', () => {
    const http = configurar('Empleado', 'marketing', 'Marketing');
    const { fixture } = crear(http, FILA);
    const comp = fixture.componentInstance;
    comp.filtros = { ...comp.filtros, desde: '2026-06-10', hasta: '2026-06-01' };
    comp.aplicar();
    expect(comp.errorPeriodo()).toBe('La fecha inicial no puede ser posterior a la final.');
    comp.filtros = { ...comp.filtros, desde: '2025-01-01', hasta: '2026-01-02' };
    comp.aplicar();
    expect(comp.errorPeriodo()).toBe('El periodo no puede superar 366 días.');
    http.expectNone((r) => r.url === '/api/v1/reportes/clientes-activos');

    comp.filtros = { desde: '2026-09-01', hasta: '2026-11-19', id_segmento: 3, id_juego: 1 };
    comp.aplicar();
    const req = http.expectOne((r) => r.url === '/api/v1/reportes/clientes-activos');
    expect(req.request.params.get('id_segmento')).toBe('3');
    expect(req.request.params.get('id_juego')).toBe('1');
    req.flush({ items: [], total: 0, pagina: 1, tamano: 20 });
    fixture.detectChanges();
    expect(fixture.nativeElement.textContent).toContain('No hay clientes con actividad en ese periodo');
  });
});

describe('Guards de comprobantes y reportes', () => {
  const ejecutar = (guard: typeof requiereReportes) =>
    TestBed.runInInjectionContext(() => guard({} as never, [] as never, {} as never));

  it('reportes: Desarrollo de Negocios, Marketing y Administrador', () => {
    configurar('Empleado', 'desarrollo-negocios', 'Desarrollo de Negocios');
    expect(ejecutar(requiereReportes)).toBe(true);
    TestBed.resetTestingModule();
    configurar('Empleado', 'marketing', 'Marketing');
    expect(ejecutar(requiereReportes)).toBe(true);
    TestBed.resetTestingModule();
    configurar('Empleado', 'automatizacion', 'Operaciones');
    expect((ejecutar(requiereReportes) as UrlTree).toString()).toBe('/automatizacion/archivos');
  });

  it('automatización: Operaciones, TI y Administrador', () => {
    configurar('Empleado', 'automatizacion', 'TI');
    expect(ejecutar(requiereAutomatizacion)).toBe(true);
    TestBed.resetTestingModule();
    configurar('Administrador', 'servicio-cliente', '');
    expect(ejecutar(requiereAutomatizacion)).toBe(true);
    TestBed.resetTestingModule();
    configurar('Empleado', 'desarrollo-negocios', 'Desarrollo de Negocios');
    expect((ejecutar(requiereAutomatizacion) as UrlTree).toString()).toBe('/reportes/clientes-activos');
  });
});
