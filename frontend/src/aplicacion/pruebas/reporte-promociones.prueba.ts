import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { PromocionReporte } from '../modelos/reportes-e-importacion';
import { SesionServicio } from '../sesion/sesion.servicio';
import { errorDePeriodo, periodoPorDefecto } from '../modulos/reportes/periodo';
import { PromocionesReporte } from '../modulos/reportes/paginas/promociones';

function configurar() {
  sessionStorage.clear();
  TestBed.configureTestingModule({ providers: [provideRouter([]), provideHttpClient(), provideHttpClientTesting()] });
  TestBed.inject(SesionServicio).iniciar({
    access_token: 't',
    token_type: 'bearer',
    expira_en: new Date(Date.now() + 3_600_000).toISOString(),
    usuario: { id_usuario: 7, rol: 'Empleado', nombre: 'Lucia', vista: 'desarrollo-negocios', gerencia: 'Desarrollo de Negocios' },
  });
  return TestBed.inject(HttpTestingController);
}

const FILA: PromocionReporte = {
  id_promocion: 1, codigo: 'PROMO001', nombre: 'Descuento especial VIP', estado: 'Activa',
  fecha_inicio: '2026-11-01', fecha_fin: '2026-12-31', puntos_requeridos: 500, cupos: 100, segmentos: 'Oro, VIP',
  canjes_periodo: 3, puntos_canjeados: 1500, cupos_usados: 4, porcentaje_uso: '4.0',
};

describe('periodo de los reportes', () => {
  it('valida el orden y el máximo de 366 días', () => {
    const { desde, hasta } = periodoPorDefecto();
    expect(errorDePeriodo(desde, hasta)).toBeNull();
    expect(errorDePeriodo('2026-06-10', '2026-06-01')).toBe('La fecha inicial no puede ser posterior a la final.');
    expect(errorDePeriodo('2025-01-01', '2026-01-02')).toBe('El periodo no puede superar 366 días.');
    expect(errorDePeriodo('2025-01-01', '2026-01-01')).toBeNull();
  });
});

describe('PromocionesReporte', () => {
  function crear(http: HttpTestingController) {
    const fixture = TestBed.createComponent(PromocionesReporte);
    fixture.detectChanges();
    const req = http.expectOne((r) => r.url === '/api/v1/reportes/promociones');
    req.flush({ items: [FILA], total: 1, pagina: 1, tamano: 20 });
    fixture.detectChanges();
    return { fixture, req };
  }

  it('muestra canjes, puntos y uso de cupos con los últimos 90 días por defecto', () => {
    const http = configurar();
    const { fixture, req } = crear(http);
    expect(req.request.params.get('hasta')).toBe(fixture.componentInstance.hoy);
    expect(req.request.params.has('estado')).toBe(false);
    const fila = fixture.nativeElement.querySelector('tbody tr').textContent as string;
    expect(fila).toContain('Descuento especial VIP');
    expect(fila).toContain('1,500');
    expect(fila).toContain('4 de 100 (4 %)');
    expect(fixture.nativeElement.textContent).toContain('Clientes más activos');
  });

  it('aplica los filtros y no consulta con un periodo inválido', () => {
    const http = configurar();
    const { fixture } = crear(http);
    const comp = fixture.componentInstance;
    comp.filtros = { ...comp.filtros, desde: '2026-11-20', hasta: '2026-11-01' };
    comp.aplicar();
    expect(comp.errorPeriodo()).toBe('La fecha inicial no puede ser posterior a la final.');
    http.expectNone((r) => r.url === '/api/v1/reportes/promociones');

    comp.filtros = { desde: '2026-10-01', hasta: '2026-11-19', estado: 'Activa', id_segmento: 3 };
    comp.aplicar();
    const req = http.expectOne((r) => r.url === '/api/v1/reportes/promociones');
    expect(req.request.params.get('estado')).toBe('Activa');
    expect(req.request.params.get('id_segmento')).toBe('3');
    req.flush({ items: [], total: 0, pagina: 1, tamano: 20 });
    fixture.detectChanges();
    expect(fixture.nativeElement.textContent).toContain('No hay promociones para esos filtros');
  });
});
