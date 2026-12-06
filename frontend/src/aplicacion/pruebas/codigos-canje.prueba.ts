import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { CodigoCanje } from '../modelos/portal';
import { CuponCanje } from '../modulos/cliente/componentes/cupon-canje';
import { MisCodigos } from '../modulos/cliente/paginas/codigos';

const BASE: CodigoCanje = {
  id_canje: 1, codigo: 'AC-7KQ2-M9XD', fecha_canje: '2026-11-19T10:30:00', fecha_uso: null, id_promocion: 4,
  codigo_promocion: 'PROMO004', promocion: 'Noche de ruleta VIP', descuento: 20, vence: '2026-12-19',
  estado_codigo: 'Disponible', aplica_a: 'Bar', tope_descuento: 30,
};

describe('MisCodigos', () => {
  function crear(codigos: CodigoCanje[]) {
    TestBed.configureTestingModule({ providers: [provideRouter([]), provideHttpClient(), provideHttpClientTesting()] });
    const http = TestBed.inject(HttpTestingController);
    const fixture = TestBed.createComponent(MisCodigos);
    fixture.detectChanges();
    http.expectOne('/api/v1/mi/canjes').flush(codigos);
    fixture.detectChanges();
    return fixture.nativeElement as HTMLElement;
  }

  it('muestra los códigos disponibles como cupones y el resto en el historial', () => {
    const el = crear([
      BASE,
      { ...BASE, id_canje: 2, codigo: 'AC-ABCD-EFGH', estado_codigo: 'Usado', fecha_uso: '2026-11-10T21:00:00', promocion: 'Cena para dos' },
      { ...BASE, id_canje: 3, codigo: 'AC-HJKM-NPQR', estado_codigo: 'Vencido', promocion: 'Primavera VIP' },
      { ...BASE, id_canje: 4, codigo: null, estado_codigo: 'Usado', promocion: 'Bienvenida' },
    ]);
    const cupones = el.querySelectorAll('app-cupon-canje');
    expect(cupones.length).toBe(1);
    expect(cupones[0].textContent).toContain('AC-7KQ2-M9XD');
    const historial = el.querySelector('tbody')?.textContent ?? '';
    expect(historial).toContain('AC-ABCD-EFGH');
    expect(historial).toContain('Vencido');
    expect(historial).toContain('Sin código');
  });

  it('invita a usar una promoción cuando no hay códigos por usar', () => {
    const el = crear([]);
    expect(el.textContent).toContain('No tienes códigos por usar');
    expect(el.querySelector('tbody')).toBeNull();
  });
});

describe('CuponCanje', () => {
  function crear(estado: 'Disponible' | 'Usado' | 'Vencido') {
    TestBed.configureTestingModule({});
    const fixture = TestBed.createComponent(CuponCanje);
    fixture.componentRef.setInput('codigo', 'AC-7KQ2-M9XD');
    fixture.componentRef.setInput('descuento', 20);
    fixture.componentRef.setInput('promocion', 'Noche de ruleta VIP');
    fixture.componentRef.setInput('vence', '2026-12-19');
    fixture.componentRef.setInput('estado', estado);
    fixture.detectChanges();
    return fixture;
  }

  it('un código disponible se puede copiar', async () => {
    const escribir = vi.fn().mockResolvedValue(undefined);
    Object.defineProperty(navigator, 'clipboard', { value: { writeText: escribir }, configurable: true });
    const fixture = crear('Disponible');
    const el = fixture.nativeElement as HTMLElement;
    // El nombre del mes depende del locale (es-PE se registra al arrancar la app, no en las pruebas)
    expect(el.textContent).toMatch(/Válido hasta el 19 de \S+ de 2026/);
    (el.querySelector('button.copiar') as HTMLButtonElement).click();
    await fixture.whenStable();
    expect(escribir).toHaveBeenCalledWith('AC-7KQ2-M9XD');
    expect(fixture.componentInstance.copiado()).toBe(true);
  });

  it('un código vencido no ofrece copiarse', () => {
    const el = crear('Vencido').nativeElement as HTMLElement;
    expect(el.textContent).toContain('Venció el');
    expect(el.querySelector('button')).toBeNull();
  });
});
