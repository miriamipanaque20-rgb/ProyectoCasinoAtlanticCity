import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { PromocionDetalle } from '../modelos/marketing';
import { ClientePerfil, Promocion, textoAlcance } from '../modelos/portal';
import { SesionServicio } from '../sesion/sesion.servicio';
import { CuponCanje } from '../modulos/cliente/componentes/cupon-canje';
import { TarjetaPromocion } from '../modulos/cliente/componentes/tarjeta-promocion';
import { PromocionMarketing } from '../modulos/marketing/paginas/promocion';
import { PerfilCliente } from '../modulos/servicio-cliente/paginas/perfil-cliente';

/** Cambio `correcciones-y-promociones`: anulación, ajuste de puntos, suspensión, alcance, tope y juego. */
function configurar(rol: 'Empleado' | 'Administrador' = 'Empleado', vista = 'servicio-cliente') {
  sessionStorage.clear();
  TestBed.configureTestingModule({ providers: [provideRouter([]), provideHttpClient(), provideHttpClientTesting()] });
  TestBed.inject(SesionServicio).iniciar({
    access_token: 't',
    token_type: 'bearer',
    expira_en: new Date(Date.now() + 3_600_000).toISOString(),
    usuario: { id_usuario: 5, rol, nombre: 'Ana', vista: vista as never },
  });
  return TestBed.inject(HttpTestingController);
}

/** Los diálogos nativos no existen en el entorno de pruebas. */
function simularDialogos(el: HTMLElement): void {
  el.querySelectorAll('dialog').forEach((d) => {
    (d as HTMLDialogElement).showModal = vi.fn();
    (d as HTMLDialogElement).close = vi.fn();
  });
}

const PERFIL: ClientePerfil = {
  id_cliente: 7, dni: '****1222', nombres: 'Rosa', apellidos: 'Vega', telefono: '****1222', correo: 'rosa@correo.pe',
  fecha_registro: '2026-11-19', estado: 'Activo', segmento: 'Bronce', saldo: 100,
  id_referente: null, dni_referente: null, nombre_referente: null,
};
const VIGENTE = {
  id_comprobante: 1, tipo: 'Boleta', numero: 'B001-000123', fecha_emision: '2026-11-19', total: '255.90', puntos: 25,
  estado: 'Vigente', motivo_anulacion: null, fecha_anulacion: null,
};

describe('PerfilCliente: anulación y ajuste de puntos', () => {
  function crear(http: HttpTestingController, comprobantes: unknown[] = [VIGENTE]) {
    const fixture = TestBed.createComponent(PerfilCliente);
    fixture.componentRef.setInput('id', 7);
    fixture.detectChanges();
    simularDialogos(fixture.nativeElement);
    http.expectOne('/api/v1/catalogos/juegos').flush([]);
    http.expectOne('/api/v1/clientes/7').flush(PERFIL);
    http.expectOne((r) => r.url === '/api/v1/clientes/7/visitas').flush({ items: [], total: 0, pagina: 1, tamano: 5 });
    http.expectOne((r) => r.url === '/api/v1/clientes/7/casos').flush({ items: [], total: 0, pagina: 1, tamano: 5 });
    http.expectOne('/api/v1/clientes/7/comprobantes').flush(comprobantes);
    fixture.detectChanges();
    return fixture;
  }

  it('anula un comprobante con motivo y actualiza el saldo', () => {
    const http = configurar();
    const fixture = crear(http);
    const comp = fixture.componentInstance;
    const el: HTMLElement = fixture.nativeElement;
    expect(el.querySelector('.indicador .btn-enlace')).toBeNull();

    comp.abrirAnulacion(comp.comprobantes()![0]);
    comp.anular(comp.comprobantes()![0]);
    http.expectNone('/api/v1/clientes/7/comprobantes/1/anular');
    expect(comp.errorDialogo()).toContain('motivo');

    comp.motivo = 'Monto mal digitado';
    comp.anular(comp.comprobantes()![0]);
    const req = http.expectOne('/api/v1/clientes/7/comprobantes/1/anular');
    expect(req.request.body).toEqual({ motivo: 'Monto mal digitado' });
    req.flush({ id_comprobante: 1, numero: 'B001-000123', puntos_descontados: 25, saldo: 75 });
    expect(comp.aviso()).toContain('-25 puntos');
    expect(comp.perfil()?.saldo).toBe(75);
    http.expectOne('/api/v1/clientes/7/comprobantes').flush([
      { ...VIGENTE, estado: 'Anulado', motivo_anulacion: 'Monto mal digitado', fecha_anulacion: '2026-11-19T10:00:00' },
    ]);
    fixture.detectChanges();
    expect(el.querySelector('tr.anulado')?.textContent).toContain('Monto mal digitado');
    expect(el.querySelector('tr.anulado')?.textContent).not.toContain('Anular');
  });

  it('muestra el motivo si el saldo no alcanza', () => {
    const http = configurar();
    const comp = crear(http).componentInstance;
    comp.motivo = 'Error';
    comp.anular(comp.comprobantes()![0]);
    http
      .expectOne('/api/v1/clientes/7/comprobantes/1/anular')
      .flush({ detail: 'El saldo del cliente (20 puntos) no alcanza', codigo: 50909 }, { status: 422, statusText: '' });
    expect(comp.errorDialogo()).toContain('no alcanza');
  });

  it('el Administrador ajusta puntos con motivo', () => {
    const http = configurar('Administrador');
    const fixture = crear(http);
    const comp = fixture.componentInstance;
    expect(fixture.nativeElement.querySelector('.indicador .btn-enlace')?.textContent).toContain('Ajustar puntos');
    comp.abrirAjuste();
    comp.puntosAjuste = 0;
    comp.motivo = 'X';
    comp.ajustar();
    http.expectNone('/api/v1/clientes/7/puntos/ajustes');

    comp.puntosAjuste = 40;
    comp.motivo = 'Visita no registrada';
    comp.ajustar();
    const req = http.expectOne('/api/v1/clientes/7/puntos/ajustes');
    expect(req.request.body).toEqual({ puntos: 40, motivo: 'Visita no registrada' });
    req.flush({ saldo: 140 });
    expect(comp.perfil()?.saldo).toBe(140);
    expect(comp.aviso()).toContain('+40');
  });
});

const DETALLE: PromocionDetalle = {
  id_promocion: 10, codigo: 'RESTO20', nombre: 'Cena 20 %', descripcion: 'Restaurante', descuento: '20.00',
  puntos_requeridos: 0, cupos: 10, cupos_disponibles: 9, canjes: 1, fecha_inicio: '2026-11-19',
  fecha_fin: '2026-12-19', estado: 'Activa', autor: 'Diego Ramos', segmentos: 'Oro', observacion_revision: null,
  fecha_aprobacion: '2026-11-19T10:00:00', ids_segmentos: [3], aplica_a: 'Restaurante', tope_descuento: '50.00',
  id_juego: 1, juego: 'Ruleta', motivo_suspension: null, fecha_suspension: null,
};

describe('PromocionMarketing: alcance, suspensión y reactivación', () => {
  function crear(http: HttpTestingController, id?: string, detalle = DETALLE) {
    const fixture = TestBed.createComponent(PromocionMarketing);
    if (id) fixture.componentRef.setInput('id', id);
    fixture.detectChanges();
    http.expectOne('/api/v1/catalogos/juegos').flush([{ id_juego: 1, nombre: 'Ruleta' }]);
    http.expectOne('/api/v1/marketing/segmentos').flush({ segmentos: [{ id_segmento: 3, segmento: 'Oro', clientes: 1 }] });
    if (id) http.expectOne(`/api/v1/promociones/${id}`).flush(detalle);
    fixture.detectChanges();
    return fixture;
  }

  it('envía el alcance, el tope y el juego al crear', () => {
    const http = configurar('Empleado', 'marketing');
    const comp = crear(http).componentInstance;
    comp.form.patchValue({ codigo: 'RESTO20', nombre: 'Cena', descripcion: 'D', fecha_fin: '2026-12-31',
      aplica_a: 'Restaurante', tope_descuento: 50, id_juego: 1 });  // prettier-ignore
    comp.alternarSegmento(3, true);
    comp.guardar();
    const cuerpo = http.expectOne('/api/v1/promociones').request.body;
    expect(cuerpo.aplica_a).toBe('Restaurante');
    expect(cuerpo.tope_descuento).toBe(50);
    expect(cuerpo.id_juego).toBe(1);
  });

  it('sin tope envía null', () => {
    const http = configurar('Empleado', 'marketing');
    const comp = crear(http).componentInstance;
    comp.form.patchValue({ codigo: 'P', nombre: 'N', descripcion: 'D', fecha_fin: '2026-12-31' });
    comp.alternarSegmento(3, true);
    comp.guardar();
    const cuerpo = http.expectOne('/api/v1/promociones').request.body;
    expect(cuerpo.tope_descuento).toBeNull();
    expect(cuerpo.aplica_a).toBe('Todos');
  });

  it('Marketing suspende con motivo', () => {
    const http = configurar('Empleado', 'marketing');
    const fixture = crear(http, '10');
    const el: HTMLElement = fixture.nativeElement;
    expect(el.textContent).toContain('Quienes juegan Ruleta');
    expect(el.textContent).toContain('S/ 50.00');
    const comp = fixture.componentInstance;
    comp.suspender();
    http.expectNone('/api/v1/promociones/10/suspender');
    fixture.detectChanges();
    expect(el.textContent).toContain('El motivo es obligatorio');

    comp.motivoSuspension = 'Descuento mal configurado';
    comp.suspender();
    const req = http.expectOne('/api/v1/promociones/10/suspender');
    expect(req.request.body).toEqual({ motivo: 'Descuento mal configurado' });
    req.flush({ id_promocion: 10, estado: 'Suspendida', avisos: 30 });
    expect(comp.aviso()).toContain('30 clientes');
    http.expectOne('/api/v1/promociones/10').flush({ ...DETALLE, estado: 'Suspendida',
      motivo_suspension: 'Descuento mal configurado', fecha_suspension: '2026-11-19T11:00:00' });  // prettier-ignore
    fixture.detectChanges();
    expect(el.textContent).toContain('Descuento mal configurado');
    expect(el.textContent).not.toContain('Reactivar promoción');
  });

  it('el Administrador reactiva una suspendida', () => {
    const http = configurar('Administrador', 'marketing');
    const suspendida = { ...DETALLE, estado: 'Suspendida' as const, motivo_suspension: 'Error',
      fecha_suspension: '2026-11-19T11:00:00' };  // prettier-ignore
    const fixture = crear(http, '10', suspendida);
    expect(fixture.nativeElement.textContent).toContain('Reactivar promoción');
    fixture.componentInstance.reactivar();
    http.expectOne('/api/v1/promociones/10/reactivar').flush({ id_promocion: 10, estado: 'Activa', avisos: 12 });
    expect(fixture.componentInstance.aviso()).toContain('reactivada y activa');
    http.expectOne('/api/v1/promociones/10').flush(DETALLE);
  });
});

describe('Cliente: alcance, tope y juego', () => {
  it('textoAlcance arma el texto para el cliente y la caja', () => {
    expect(textoAlcance('Todos', null)).toBe('En todos los consumos');
    expect(textoAlcance('Restaurante', 50)).toBe('En Restaurante, hasta S/ 50.00 de descuento');
  });

  it('la tarjeta muestra dónde se aplica y el juego', () => {
    TestBed.configureTestingModule({ providers: [provideRouter([])] });
    const fixture = TestBed.createComponent(TarjetaPromocion);
    const promo: Promocion = {
      id_promocion: 9, codigo: 'RESTO20', nombre: 'Cena 20 %', descripcion: 'D', descuento: 20, puntos_requeridos: 0,
      fecha_inicio: '2026-11-19', fecha_fin: '2026-12-19', cupos_disponibles: 9, puntos_faltantes: 0, ya_canjeada: false,
      aplica_a: 'Bar', tope_descuento: 30, juego: 'Ruleta',
    };
    fixture.componentRef.setInput('promocion', promo);
    fixture.detectChanges();
    const texto = (fixture.nativeElement as HTMLElement).textContent;
    expect(texto).toContain('En Bar, hasta S/ 30.00 de descuento');
    expect(texto).toContain('Para quienes juegan Ruleta');
  });

  it('el cupón muestra el alcance', () => {
    const fixture = TestBed.createComponent(CuponCanje);
    fixture.componentRef.setInput('codigo', 'AC-7KQ2-M9XD');
    fixture.componentRef.setInput('descuento', 20);
    fixture.componentRef.setInput('promocion', 'Cena 20 %');
    fixture.componentRef.setInput('vence', '2026-12-19');
    fixture.componentRef.setInput('aplicaA', 'Restaurante');
    fixture.componentRef.setInput('tope', 50);
    fixture.detectChanges();
    expect((fixture.nativeElement as HTMLElement).textContent).toContain('En Restaurante, hasta S/ 50.00 de descuento');
  });
});
