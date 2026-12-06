import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { Router, provideRouter } from '@angular/router';
import { validarAdjuntos } from '../servicios/adjuntos';
import { CasoDetalle } from '../modelos/portal';
import { SesionServicio } from '../sesion/sesion.servicio';
import { FormularioCaso } from '../compartido/casos/formulario-caso';
import { Ingreso } from '../modulos/ingreso/ingreso';
import { HistorialPuntos } from '../modulos/cliente/paginas/historial';
import { DetalleCasoServicio } from '../modulos/servicio-cliente/paginas/detalle-caso';

function configurar() {
  sessionStorage.clear();
  TestBed.configureTestingModule({ providers: [provideRouter([]), provideHttpClient(), provideHttpClientTesting()] });
  return TestBed.inject(HttpTestingController);
}

function escribir(el: HTMLElement, selector: string, valor: string) {
  const input = el.querySelector(selector) as HTMLInputElement | HTMLTextAreaElement;
  input.value = valor;
  input.dispatchEvent(new Event('input'));
}

describe('Ingreso', () => {
  it('ingresa como cliente y navega a su inicio', async () => {
    const http = configurar();
    const navegar = vi.spyOn(TestBed.inject(Router), 'navigateByUrl').mockResolvedValue(true);
    const fixture = TestBed.createComponent(Ingreso);
    fixture.detectChanges();
    http.expectOne('/api/v1/catalogos/gerencias').flush([{ id_gerencia: 1, nombre: 'Servicio al Cliente' }]);

    const el: HTMLElement = fixture.nativeElement;
    escribir(el, '#correo', 'cliente1@atlanticcity.pe');
    escribir(el, '#password-cliente', 'Demo2026!');
    (el.querySelectorAll('form')[0] as HTMLFormElement).dispatchEvent(new Event('submit'));

    const req = http.expectOne('/api/v1/auth/login-cliente');
    expect(req.request.body).toEqual({ correo: 'cliente1@atlanticcity.pe', password: 'Demo2026!' });
    req.flush({
      access_token: 't',
      token_type: 'bearer',
      expira_en: new Date(Date.now() + 3_600_000).toISOString(),
      usuario: { id_usuario: 2, rol: 'Cliente', nombre: 'Carlos', vista: 'cliente' },
    });
    expect(navegar).toHaveBeenCalledWith('/cliente/inicio');
    expect(TestBed.inject(SesionServicio).activa()).toBe(true);
  });

  it('muestra el mensaje genérico cuando las credenciales fallan', () => {
    const http = configurar();
    const fixture = TestBed.createComponent(Ingreso);
    fixture.detectChanges();
    http.expectOne('/api/v1/catalogos/gerencias').flush([]);
    const el: HTMLElement = fixture.nativeElement;
    escribir(el, '#correo', 'cliente1@atlanticcity.pe');
    escribir(el, '#password-cliente', 'mala');
    (el.querySelectorAll('form')[0] as HTMLFormElement).dispatchEvent(new Event('submit'));
    http
      .expectOne('/api/v1/auth/login-cliente')
      .flush({ detail: 'Correo, código o contraseña incorrectos' }, { status: 401, statusText: '' });
    fixture.detectChanges();
    expect(el.querySelector('[role="alert"]')?.textContent).toContain('Correo, código o contraseña incorrectos');
  });

  it('no envía el formulario de empleado sin gerencia', () => {
    const http = configurar();
    const fixture = TestBed.createComponent(Ingreso);
    fixture.detectChanges();
    http.expectOne('/api/v1/catalogos/gerencias').flush([{ id_gerencia: 1, nombre: 'Servicio al Cliente' }]);
    const el: HTMLElement = fixture.nativeElement;
    escribir(el, '#codigo', 'EMP002');
    escribir(el, '#password-empleado', 'Demo2026!');
    (el.querySelectorAll('form')[1] as HTMLFormElement).dispatchEvent(new Event('submit'));
    fixture.detectChanges();
    http.expectNone('/api/v1/auth/login-empleado');
    expect(el.textContent).toContain('Selecciona tu gerencia.');
  });
});

describe('validarAdjuntos', () => {
  const archivo = (nombre: string, bytes = 10) => new File([new Uint8Array(bytes)], nombre);

  it('acepta hasta 3 archivos PDF, JPG o PNG', () => {
    expect(validarAdjuntos([archivo('a.pdf'), archivo('b.jpeg'), archivo('c.png')])).toBeNull();
  });

  it('rechaza un cuarto archivo, otros formatos y más de 5 MB', () => {
    expect(validarAdjuntos([archivo('a.pdf'), archivo('b.pdf'), archivo('c.pdf'), archivo('d.pdf')])).toContain('3');
    expect(validarAdjuntos([archivo('virus.exe')])).toContain('no es PDF, JPG o PNG');
    expect(validarAdjuntos([archivo('grande.pdf', 5 * 1024 * 1024 + 1)])).toContain('5 MB');
  });
});

describe('FormularioCaso', () => {
  it('no emite si faltan asunto y categoría, y emite el caso completo', () => {
    const http = configurar();
    const fixture = TestBed.createComponent(FormularioCaso);
    const emitidos: unknown[] = [];
    fixture.componentInstance.enviar.subscribe((c) => emitidos.push(c));
    fixture.detectChanges();
    http.expectOne('/api/v1/catalogos/categorias-caso').flush([{ id_categoria: 2, nombre: 'Problemas con puntos' }]);
    fixture.detectChanges();

    const el: HTMLElement = fixture.nativeElement;
    (el.querySelector('form') as HTMLFormElement).dispatchEvent(new Event('submit'));
    fixture.detectChanges();
    expect(emitidos).toEqual([]);
    expect(el.textContent).toContain('Escribe el asunto.');

    fixture.componentInstance.form.setValue({
      tipo: 'Queja',
      id_categoria: 2,
      asunto: '  Puntos  ',
      descripcion: 'No veo mis puntos',
    });
    (el.querySelector('form') as HTMLFormElement).dispatchEvent(new Event('submit'));
    expect(emitidos).toEqual([
      { tipo: 'Queja', id_categoria: 2, asunto: 'Puntos', descripcion: 'No veo mis puntos', archivos: [] },
    ]);
  });
});

describe('HistorialPuntos', () => {
  it('envía los filtros al backend', () => {
    const http = configurar();
    const fixture = TestBed.createComponent(HistorialPuntos);
    fixture.detectChanges();
    http.expectOne('/api/v1/mi/inicio').flush({ perfil: { saldo: 270 }, ultimos_movimientos: [], promociones: [] });
    http.expectOne((r) => r.url === '/api/v1/mi/puntos/movimientos').flush({ items: [], total: 0, pagina: 1, tamano: 10 });

    fixture.componentInstance.filtros.setValue({ desde: '2026-11-01', hasta: '2026-11-30', tipo: 'Canje', concepto: ' canje ' });
    fixture.componentInstance.aplicar();
    const req = http.expectOne((r) => r.url === '/api/v1/mi/puntos/movimientos');
    expect(req.request.params.get('tipo')).toBe('Canje');
    expect(req.request.params.get('desde')).toBe('2026-11-01');
    expect(req.request.params.get('concepto')).toBe('canje');
  });

  it('no consulta con un rango de fechas invertido', () => {
    const http = configurar();
    const fixture = TestBed.createComponent(HistorialPuntos);
    fixture.detectChanges();
    http.expectOne('/api/v1/mi/inicio').flush({ perfil: { saldo: 0 }, ultimos_movimientos: [], promociones: [] });
    http.expectOne((r) => r.url === '/api/v1/mi/puntos/movimientos').flush({ items: [], total: 0, pagina: 1, tamano: 10 });
    fixture.componentInstance.filtros.setValue({ desde: '2026-11-30', hasta: '2026-11-01', tipo: '', concepto: '' });
    fixture.componentInstance.aplicar();
    http.expectNone((r) => r.url === '/api/v1/mi/puntos/movimientos');
    expect(fixture.componentInstance.error()).toContain('fecha inicial');
  });
});

describe('DetalleCasoServicio', () => {
  const caso: CasoDetalle = {
    id_incidencia: 44, numero_caso: 'AC-1044', tipo: 'Solicitud', id_categoria: 2, categoria: 'Puntos',
    asunto: 'Consulta', descripcion: 'Detalle', estado: 'En proceso', respuesta_solucion: null,
    fecha_registro: '2026-11-19T10:00:00', fecha_cierre: null, id_cliente: 1, cliente: 'Carlos',
    dni_cliente: '****5896', id_responsable: 2, responsable: 'Lucia', historial: [], adjuntos: [],
  };

  it('exige la solución para resolver y luego envía el cambio', () => {
    const http = configurar();
    const fixture = TestBed.createComponent(DetalleCasoServicio);
    fixture.componentRef.setInput('id', 44);
    fixture.detectChanges();
    http.expectOne('/api/v1/casos/44').flush(caso);
    fixture.detectChanges();

    const comp = fixture.componentInstance;
    expect(comp.siguientes()).toEqual(['Resuelta']);
    comp.guardar();
    http.expectNone('/api/v1/casos/44/estado');
    expect(comp.faltaRespuesta()).toBe(true);

    comp.form.controls.respuesta.setValue('Se abonaron los puntos.');
    comp.guardar();
    const req = http.expectOne('/api/v1/casos/44/estado');
    expect(req.request.body).toEqual({ estado: 'Resuelta', respuesta: 'Se abonaron los puntos.', comentario: null });
    req.flush({ ...caso, estado: 'Resuelta', respuesta_solucion: 'Se abonaron los puntos.' });
    expect(comp.siguientes()).toEqual([]);
  });
});
