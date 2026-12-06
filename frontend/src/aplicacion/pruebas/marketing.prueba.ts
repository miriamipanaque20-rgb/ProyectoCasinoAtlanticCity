import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { UrlTree, provideRouter } from '@angular/router';
import { PromocionDetalle } from '../modelos/marketing';
import { Promocion } from '../modelos/portal';
import { requiereMarketing } from '../sesion/permisos';
import { SesionServicio } from '../sesion/sesion.servicio';
import { CampanaAvisos } from '../modulos/cliente/componentes/campana-avisos';
import { TarjetaPromocion } from '../modulos/cliente/componentes/tarjeta-promocion';
import { PromocionesCliente } from '../modulos/cliente/paginas/promociones';
import { PromocionMarketing } from '../modulos/marketing/paginas/promocion';
import { SegmentosMarketing } from '../modulos/marketing/paginas/segmentos';

function configurar(rol: 'Empleado' | 'Administrador' | 'Cliente' = 'Empleado', vista = 'marketing') {
  sessionStorage.clear();
  TestBed.configureTestingModule({ providers: [provideRouter([]), provideHttpClient(), provideHttpClientTesting()] });
  TestBed.inject(SesionServicio).iniciar({
    access_token: 't',
    token_type: 'bearer',
    expira_en: new Date(Date.now() + 3_600_000).toISOString(),
    usuario: { id_usuario: 6, rol, nombre: 'Diego Ramos', vista: vista as never },
  });
  return TestBed.inject(HttpTestingController);
}

const SEGMENTOS = {
  segmentos: [
    { id_segmento: 4, segmento: 'VIP', clientes: 0 },
    { id_segmento: 3, segmento: 'Oro', clientes: 1 },
  ],
  ultima_ejecucion: null,
};
const FILA = {
  id_cliente: 1, nombres: 'Carlos', apellidos: 'Ramirez', id_segmento: 3, segmento: 'Oro',
  segmento_desde: '2026-11-01', visitas_90: 12, id_juego_afinidad: 1, afinidad: 'Ruleta',
};

describe('SegmentosMarketing', () => {
  function crear(http: HttpTestingController, conGasto: boolean) {
    const fixture = TestBed.createComponent(SegmentosMarketing);
    fixture.detectChanges();
    http.expectOne('/api/v1/catalogos/juegos').flush([{ id_juego: 1, nombre: 'Ruleta', descripcion: null }]);
    http.expectOne('/api/v1/marketing/segmentos').flush(SEGMENTOS);
    http
      .expectOne((r) => r.url === '/api/v1/marketing/segmentos/clientes')
      .flush({ items: [conGasto ? { ...FILA, gasto_90: '150.00' } : FILA], total: 1, pagina: 1, tamano: 20 });
    fixture.detectChanges();
    return fixture;
  }

  it('Marketing no ve la columna de gasto', () => {
    const http = configurar();
    const el: HTMLElement = crear(http, false).nativeElement;
    expect(el.querySelector('table')?.textContent).toContain('Ruleta');
    expect(el.querySelector('thead')?.textContent).not.toContain('Gasto');
  });

  it('el Administrador ve el gasto', () => {
    const http = configurar('Administrador', 'servicio-cliente');
    const el: HTMLElement = crear(http, true).nativeElement;
    expect(el.querySelector('thead')?.textContent).toContain('Gasto');
  });

  it('recalcular muestra cuántos clientes cambiaron', () => {
    const http = configurar();
    const fixture = crear(http, false);
    fixture.componentInstance.recalcular();
    http.expectOne('/api/v1/marketing/segmentos/recalcular').flush({ id_ejecucion: 2, clientes_evaluados: 3, cambios: 2 });
    expect(fixture.componentInstance.aviso()).toContain('2 clientes cambiaron');
  });
});

describe('PromocionMarketing', () => {
  const borrador: PromocionDetalle = {
    id_promocion: 10, codigo: 'PROMO010', nombre: 'Noche de blackjack', descripcion: 'Mesa', descuento: '15.00',
    puntos_requeridos: 200, cupos: 40, cupos_disponibles: 40, canjes: 0, fecha_inicio: '2026-11-20',
    fecha_fin: '2026-12-20', estado: 'Borrador', autor: 'Diego Ramos', segmentos: 'Oro',
    observacion_revision: null, fecha_aprobacion: null, ids_segmentos: [3], aplica_a: 'Todos', tope_descuento: null,
    id_juego: null, juego: null, motivo_suspension: null, fecha_suspension: null,
  };

  it('no crea la promoción sin segmentos ni con fechas invertidas', () => {
    const http = configurar();
    const fixture = TestBed.createComponent(PromocionMarketing);
    fixture.detectChanges();
    http.expectOne('/api/v1/marketing/segmentos').flush(SEGMENTOS);
    const comp = fixture.componentInstance;
    comp.form.patchValue({ codigo: 'P1', nombre: 'N', descripcion: 'D', fecha_inicio: '2026-12-01', fecha_fin: '2026-11-01' });
    comp.guardar();
    http.expectNone('/api/v1/promociones');
    expect(comp.fechasInvertidas()).toBe(true);

    comp.form.patchValue({ fecha_fin: '2026-12-31' });
    comp.alternarSegmento(3, true);
    comp.guardar();
    const req = http.expectOne('/api/v1/promociones');
    expect(req.request.body.segmentos).toEqual([3]);
  });

  it('el Administrador no devuelve sin observación y luego devuelve', () => {
    const http = configurar('Administrador', 'servicio-cliente');
    const fixture = TestBed.createComponent(PromocionMarketing);
    fixture.componentRef.setInput('id', '10');
    fixture.detectChanges();
    http.expectOne('/api/v1/marketing/segmentos').flush(SEGMENTOS);
    http.expectOne('/api/v1/promociones/10').flush(borrador);
    fixture.detectChanges();
    expect(fixture.nativeElement.textContent).toContain('Aprobar promoción');

    const comp = fixture.componentInstance;
    comp.devolver();
    http.expectNone('/api/v1/promociones/10/devolver');
    expect(comp.intentoDevolver()).toBe(true);

    comp.observacion = 'Ajusta el descuento';
    comp.devolver();
    const req = http.expectOne('/api/v1/promociones/10/devolver');
    expect(req.request.body).toEqual({ observacion: 'Ajusta el descuento' });
    req.flush({ ...borrador, observacion_revision: 'Ajusta el descuento' });
    expect(comp.aviso()).toContain('devuelta');
  });

  it('Marketing no ve los botones de revisión', () => {
    const http = configurar();
    const fixture = TestBed.createComponent(PromocionMarketing);
    fixture.componentRef.setInput('id', '10');
    fixture.detectChanges();
    http.expectOne('/api/v1/marketing/segmentos').flush(SEGMENTOS);
    http.expectOne('/api/v1/promociones/10').flush(borrador);
    fixture.detectChanges();
    expect(fixture.nativeElement.textContent).not.toContain('Aprobar promoción');
  });
});

const PROMO: Promocion = {
  id_promocion: 4, codigo: 'PROMO004', nombre: 'Noche de ruleta VIP', descripcion: 'Mesa', descuento: 20,
  puntos_requeridos: 300, fecha_inicio: '2026-11-19', fecha_fin: '2026-12-19', cupos_disponibles: 49,
  puntos_faltantes: 0, ya_canjeada: false, aplica_a: 'Todos', tope_descuento: null, juego: null,
};

describe('TarjetaPromocion', () => {
  function crear(p: Promocion) {
    TestBed.configureTestingModule({ providers: [provideRouter([])] });
    const fixture = TestBed.createComponent(TarjetaPromocion);
    fixture.componentRef.setInput('promocion', p);
    fixture.componentRef.setInput('canjeable', true);
    fixture.detectChanges();
    return fixture.nativeElement as HTMLElement;
  }

  it('ofrece usarla cuando el saldo alcanza', () => {
    expect(crear(PROMO).textContent).toContain('Usar promoción');
  });

  it('no la ofrece si faltan puntos', () => {
    const el = crear({ ...PROMO, puntos_faltantes: 350 });
    expect(el.textContent).toContain('Te faltan 350 pts');
    expect(el.querySelector('button')).toBeNull();
  });

  it('marca la promoción canjeada y lleva a su código', () => {
    const el = crear({ ...PROMO, ya_canjeada: true });
    expect(el.textContent).toContain('Canjeada');
    expect(el.querySelector('button')).toBeNull();
    expect(el.querySelector('a.ver-codigo')?.getAttribute('href')).toBe('/cliente/codigos');
  });
});

describe('PromocionesCliente', () => {
  it('confirma, canjea y muestra el código y el nuevo saldo', () => {
    const http = configurar('Cliente', 'cliente');
    const fixture = TestBed.createComponent(PromocionesCliente);
    fixture.detectChanges();
    http.expectOne('/api/v1/mi/inicio').flush({ perfil: { saldo: 670 }, ultimos_movimientos: [], promociones: [] });
    http.expectOne('/api/v1/mi/promociones').flush([PROMO]);
    fixture.detectChanges();

    const dialogo = fixture.nativeElement.querySelector('dialog') as HTMLDialogElement;
    dialogo.showModal = vi.fn();
    dialogo.close = vi.fn();
    const comp = fixture.componentInstance;
    comp.confirmar(PROMO);
    fixture.detectChanges();
    expect(dialogo.textContent).toContain('Te quedarán 370 puntos');

    comp.canjear(PROMO);
    http.expectOne('/api/v1/mi/promociones/4/canje').flush({
      id_canje: 1, saldo: 370, cupos_disponibles: 48, estado_promocion: 'Activa',
      codigo: 'AC-7KQ2-M9XD', descuento: 20, vence: '2026-12-19',
    });
    expect(comp.exito()).toContain('Tu nuevo saldo es 370 pts');
    http.expectOne('/api/v1/mi/inicio').flush({ perfil: { saldo: 370 }, ultimos_movimientos: [], promociones: [] });
    http.expectOne('/api/v1/mi/promociones').flush([{ ...PROMO, ya_canjeada: true }]);
    fixture.detectChanges();
    // El diálogo sigue abierto y muestra el código para presentarlo en caja
    expect(dialogo.close).not.toHaveBeenCalled();
    expect(dialogo.textContent).toContain('Este es tu código');
    expect(dialogo.querySelector('.codigo')?.textContent).toBe('AC-7KQ2-M9XD');
    expect(dialogo.textContent).toContain('20%');
  });

  it('muestra el motivo cuando el canje es rechazado', () => {
    const http = configurar('Cliente', 'cliente');
    const fixture = TestBed.createComponent(PromocionesCliente);
    fixture.detectChanges();
    http.expectOne('/api/v1/mi/inicio').flush({ perfil: { saldo: 670 }, ultimos_movimientos: [], promociones: [] });
    http.expectOne('/api/v1/mi/promociones').flush([PROMO]);
    const dialogo = fixture.nativeElement.querySelector('dialog') as HTMLDialogElement;
    dialogo.close = vi.fn();
    fixture.componentInstance.canjear(PROMO);
    http
      .expectOne('/api/v1/mi/promociones/4/canje')
      .flush({ detail: 'Esta promoción ya no tiene cupos', codigo: 50704 }, { status: 409, statusText: '' });
    expect(fixture.componentInstance.error()).toBe('Esta promoción ya no tiene cupos');
  });
});

describe('CampanaAvisos', () => {
  it('muestra los no leídos y los marca como leídos al abrir', () => {
    const http = configurar('Cliente', 'cliente');
    const fixture = TestBed.createComponent(CampanaAvisos);
    fixture.detectChanges();
    http.expectOne('/api/v1/mi/notificaciones/no-leidas').flush({ no_leidas: 2 });
    fixture.detectChanges();
    expect(fixture.nativeElement.querySelector('.contador')?.textContent).toBe('2');

    fixture.componentInstance.alternar();
    http.expectOne((r) => r.url === '/api/v1/mi/notificaciones').flush({
      items: [{ id_notificacion: 5, mensaje: 'Tienes una nueva promoción: Noche de ruleta VIP', fecha: '2026-11-19T10:00:00',
        estado: 'No leida', id_promocion: 4 }],
      total: 1, pagina: 1, tamano: 10,
    });
    http.expectOne('/api/v1/mi/notificaciones/leer').flush({ marcadas: 2 });
    fixture.detectChanges();
    expect(fixture.nativeElement.textContent).toContain('Noche de ruleta VIP');
    expect(fixture.nativeElement.querySelector('.contador')).toBeNull();
  });
});

describe('requiereMarketing', () => {
  const ejecutar = () => TestBed.runInInjectionContext(() => requiereMarketing({} as never, [] as never, {} as never));

  it('deja pasar a Marketing y al Administrador', () => {
    configurar();
    expect(ejecutar()).toBe(true);
    TestBed.resetTestingModule();
    configurar('Administrador', 'servicio-cliente');
    expect(ejecutar()).toBe(true);
  });

  it('lleva a otras gerencias a su inicio', () => {
    configurar('Empleado', 'servicio-cliente');
    expect((ejecutar() as UrlTree).toString()).toBe('/servicio-cliente/resumen');
  });
});
