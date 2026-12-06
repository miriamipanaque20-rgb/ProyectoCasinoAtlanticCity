import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { CasoDetalle, HistorialCaso } from '../modelos/portal';
import { SesionServicio } from '../sesion/sesion.servicio';
import { VistaCaso } from '../compartido/casos/vista-caso';
import { ArchivosAutomatizacion } from '../modulos/automatizacion/paginas/archivos';
import { DetalleCasoCliente } from '../modulos/cliente/paginas/detalle-caso';
import { ClientesActivos } from '../modulos/reportes/paginas/clientes-activos';
import { DetalleCasoServicio } from '../modulos/servicio-cliente/paginas/detalle-caso';

/** Cambio `atencion-e-integracion`: comentarios, reapertura, avisos, comprobantes por CSV y reportes en CSV. */
function configurar(rol: 'Cliente' | 'Empleado' | 'Administrador' = 'Cliente', vista = 'cliente') {
  sessionStorage.clear();
  TestBed.configureTestingModule({ providers: [provideRouter([]), provideHttpClient(), provideHttpClientTesting()] });
  TestBed.inject(SesionServicio).iniciar({
    access_token: 't',
    token_type: 'bearer',
    expira_en: new Date(Date.now() + 3_600_000).toISOString(),
    usuario: { id_usuario: 2, rol, nombre: 'Carlos', vista: vista as never },
  });
  return TestBed.inject(HttpTestingController);
}

const HISTORIAL: HistorialCaso[] = [
  { id_historial: 1, estado_anterior: null, estado_nuevo: 'Pendiente', comentario: 'Caso registrado',
    fecha_cambio: '2026-11-19T10:00:00', empleado: null, tipo: 'Estado', es_cliente: false, cliente: null },
  { id_historial: 2, estado_anterior: 'Pendiente', estado_nuevo: 'Pendiente', comentario: 'Adjunto el ticket',
    fecha_cambio: '2026-11-19T11:00:00', empleado: null, tipo: 'Comentario', es_cliente: true, cliente: 'Carlos Ramirez' },
  { id_historial: 3, estado_anterior: 'Pendiente', estado_nuevo: 'Pendiente', comentario: 'Lo revisamos',
    fecha_cambio: '2026-11-19T12:00:00', empleado: 'Lucia Castillo', tipo: 'Comentario', es_cliente: false, cliente: null },
];  // prettier-ignore

function caso(cambios: Partial<CasoDetalle> = {}): CasoDetalle {
  return {
    id_incidencia: 44, numero_caso: 'AC-1044', tipo: 'Problema', id_categoria: 2, categoria: 'Puntos',
    asunto: 'Puntos no abonados', descripcion: 'No veo mis puntos', estado: 'Pendiente', respuesta_solucion: null,
    fecha_registro: '2026-11-19T10:00:00', fecha_cierre: null, id_cliente: 1, cliente: 'Carlos Ramirez',
    dni_cliente: '****5896', id_responsable: null, responsable: null, historial: HISTORIAL, adjuntos: [],
    ...cambios,
  } as CasoDetalle;  // prettier-ignore
}

describe('VistaCaso: historial con comentarios', () => {
  it('muestra los comentarios con su autor y la reapertura del cliente', () => {
    configurar();
    const fixture = TestBed.createComponent(VistaCaso);
    const reabierto: HistorialCaso = { ...HISTORIAL[0], id_historial: 4, estado_anterior: 'Resuelta',
      estado_nuevo: 'Pendiente', comentario: 'Volvió a pasar', es_cliente: true, cliente: 'Carlos Ramirez' };  // prettier-ignore
    fixture.componentRef.setInput('caso', caso({ historial: [...HISTORIAL, reabierto], respuesta_solucion: 'Se abonaron' }));
    fixture.detectChanges();
    const texto = (fixture.nativeElement as HTMLElement).textContent ?? '';
    expect(texto).toContain('Adjunto el ticket');
    expect(texto).toContain('Lucia Castillo');
    expect(texto).toContain('El cliente reabrió el caso');
    expect(texto).toContain('Solución anterior');
    const comp = fixture.componentInstance;
    expect(comp.autor(HISTORIAL[1])).toBe('Tú');
    expect(comp.autor(HISTORIAL[0])).toBe('');
  });
});

describe('DetalleCasoCliente: comentar y reabrir', () => {
  function crear(http: HttpTestingController, c: CasoDetalle) {
    const fixture = TestBed.createComponent(DetalleCasoCliente);
    fixture.componentRef.setInput('id', 44);
    fixture.detectChanges();
    http.expectOne('/api/v1/mi/casos/44').flush(c);
    fixture.detectChanges();
    return fixture;
  }

  it('el cliente comenta un caso abierto', () => {
    const http = configurar();
    const comp = crear(http, caso()).componentInstance;
    comp.comentar();
    http.expectNone('/api/v1/mi/casos/44/comentarios');
    expect(comp.error()).toBe('Escribe tu comentario.');
    comp.texto = 'Más datos';
    comp.comentar();
    const req = http.expectOne('/api/v1/mi/casos/44/comentarios');
    expect(req.request.body).toEqual({ comentario: 'Más datos' });
    req.flush(caso());
    expect(comp.aviso()).toBe('Comentario enviado.');
    expect(comp.texto).toBe('');
  });

  it('reabre un caso resuelto hace pocos días', () => {
    const http = configurar();
    const cierre = new Date(Date.now() - 3 * 86_400_000).toISOString();
    const fixture = crear(http, caso({ estado: 'Resuelta', respuesta_solucion: 'Listo', fecha_cierre: cierre }));
    expect(fixture.nativeElement.textContent).toContain('¿La solución no te sirvió?');
    const comp = fixture.componentInstance;
    comp.texto = 'Volvió a pasar';
    comp.reabrir();
    const req = http.expectOne('/api/v1/mi/casos/44/reabrir');
    expect(req.request.body).toEqual({ motivo: 'Volvió a pasar' });
    req.flush(caso({ respuesta_solucion: 'Listo' }));
    expect(comp.aviso()).toContain('Reabriste el caso');
  });

  it('pasados 15 días ya no ofrece reabrir', () => {
    const http = configurar();
    const cierre = new Date(Date.now() - 20 * 86_400_000).toISOString();
    const fixture = crear(http, caso({ estado: 'Resuelta', respuesta_solucion: 'Listo', fecha_cierre: cierre }));
    expect(fixture.componentInstance.puedeReabrir()).toBe(false);
    expect(fixture.nativeElement.textContent).toContain('registra un caso nuevo');
  });
});

describe('DetalleCasoServicio: comentario al cliente', () => {
  it('envía el comentario sin cambiar el estado', () => {
    const http = configurar('Empleado', 'servicio-cliente');
    const fixture = TestBed.createComponent(DetalleCasoServicio);
    fixture.componentRef.setInput('id', 44);
    fixture.detectChanges();
    http.expectOne('/api/v1/casos/44').flush(caso());
    fixture.detectChanges();
    const comp = fixture.componentInstance;
    comp.comentarioCliente = 'Lo revisamos';
    comp.comentar();
    const req = http.expectOne('/api/v1/casos/44/comentarios');
    expect(req.request.body).toEqual({ comentario: 'Lo revisamos' });
    req.flush(caso());
    expect(comp.guardado()).toContain('El cliente recibió un aviso');
  });
});

describe('Automatización: importación de comprobantes', () => {
  it('envía el archivo al endpoint de comprobantes y muestra los puntos abonados', () => {
    const http = configurar('Empleado', 'automatizacion');
    const fixture = TestBed.createComponent(ArchivosAutomatizacion);
    fixture.detectChanges();
    const comp = fixture.componentInstance;
    comp.cambiarTipo('comprobantes');
    fixture.detectChanges();
    expect(fixture.nativeElement.textContent).toContain('fecha_emision');
    comp.archivo.set(new File(['dni,tipo,numero,fecha_emision,total\n'], 'comprobantes.csv', { type: 'text/csv' }));
    comp.importar();
    http.expectOne('/api/v1/automatizacion/importaciones/comprobantes').flush({
      filas_leidas: 2, registrados: 1, puntos: 25, rechazados: 1,
      errores: [{ fila: 3, dni: '00000000', motivo: 'No hay un cliente con ese DNI' }],
    });  // prettier-ignore
    fixture.detectChanges();
    const texto = fixture.nativeElement.textContent;
    expect(texto).toContain('Puntos abonados');
    expect(texto).toContain('No hay un cliente con ese DNI');
  });
});

describe('Reportes: descarga en CSV', () => {
  it('descarga el reporte con los filtros aplicados', () => {
    const http = configurar('Empleado', 'desarrollo-negocios');
    const fixture = TestBed.createComponent(ClientesActivos);
    fixture.detectChanges();
    http.expectOne('/api/v1/catalogos/juegos').flush([]);
    http.expectOne((r) => r.url === '/api/v1/reportes/clientes-activos').flush({ items: [], total: 0, pagina: 1, tamano: 20 });
    const comp = fixture.componentInstance;
    URL.createObjectURL = vi.fn(() => 'blob:x');
    URL.revokeObjectURL = vi.fn();
    comp.descargar();
    const req = http.expectOne((r) => r.url === '/api/v1/reportes/clientes-activos/csv');
    expect(req.request.params.has('desde')).toBe(true);
    expect(req.request.params.has('pagina')).toBe(false);
    req.flush(new Blob(['a,b']), { headers: { 'Content-Disposition': 'attachment; filename="clientes_activos_20261119.csv"' } });
    expect(comp.descargando()).toBe(false);
  });
});
