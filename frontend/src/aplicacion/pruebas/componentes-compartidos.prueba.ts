import { Component, signal } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { InsigniaEstado } from '../compartido/componentes/insignia-estado';
import { Paginador } from '../compartido/componentes/paginador';
import { OpcionMenu, PlantillaPortal } from '../compartido/plantilla/plantilla-portal';

describe('InsigniaEstado', () => {
  it.each([
    ['Resuelta', 'tono-exito'],
    ['En proceso', 'tono-info'],
    ['Pendiente', 'tono-alerta'],
    ['Otro', 'tono-neutro'],
  ])('usa el tono correcto para %s', (estado, clase) => {
    const fixture = TestBed.createComponent(InsigniaEstado);
    fixture.componentRef.setInput('estado', estado);
    fixture.detectChanges();
    const span: HTMLElement = fixture.nativeElement.querySelector('span');
    expect(span.className).toContain(clase);
    expect(span.textContent?.trim()).toBe(estado);
  });
});

describe('Paginador', () => {
  function crear(pagina: number, total: number) {
    const fixture = TestBed.createComponent(Paginador);
    fixture.componentRef.setInput('pagina', pagina);
    fixture.componentRef.setInput('tamano', 20);
    fixture.componentRef.setInput('total', total);
    fixture.detectChanges();
    return fixture;
  }

  it('calcula las páginas y emite la siguiente', () => {
    const fixture = crear(1, 45);
    const emitidas: number[] = [];
    fixture.componentInstance.cambiar.subscribe((p) => emitidas.push(p));
    expect(fixture.nativeElement.textContent).toContain('Página 1 de 3');
    const [anterior, siguiente] = fixture.nativeElement.querySelectorAll('button');
    expect(anterior.disabled).toBe(true);
    siguiente.click();
    expect(emitidas).toEqual([2]);
  });

  it('no muestra controles con una sola página', () => {
    const fixture = crear(1, 3);
    expect(fixture.nativeElement.querySelectorAll('button').length).toBe(0);
    expect(fixture.nativeElement.textContent).toContain('3 registros');
  });
});

@Component({
  imports: [PlantillaPortal],
  template: `
    <app-plantilla-portal seccion="Mi experiencia" [menu]="menu" usuarioNombre="María López"
      usuarioDetalle="Cliente · Socia Oro" [ubicacion]="['Cliente', 'Inicio']" (salir)="salidas.set(salidas() + 1)">
      <p id="dentro">Contenido</p>
    </app-plantilla-portal>
  `,
})
class Anfitrion {
  menu: OpcionMenu[] = [
    { ruta: '/cliente/inicio', etiqueta: 'Inicio', icono: 'inicio' },
    { ruta: '/cliente/soporte', etiqueta: 'Soporte', icono: 'soporte' },
  ];
  salidas = signal(0);
}

describe('PlantillaPortal', () => {
  it('muestra el menú, la ubicación, las iniciales y el contenido, y emite salir', () => {
    TestBed.configureTestingModule({ providers: [provideRouter([])] });
    const fixture = TestBed.createComponent(Anfitrion);
    fixture.detectChanges();
    const el: HTMLElement = fixture.nativeElement;
    const enlaces = el.querySelectorAll('nav a');
    expect(enlaces.length).toBe(2);
    expect(enlaces[1].textContent).toContain('Soporte');
    expect(el.querySelector('.ubicacion')?.textContent).toContain('Inicio');
    expect(el.querySelector('.avatar')?.textContent?.trim()).toBe('ML');
    expect(el.querySelector('#dentro')).not.toBeNull();

    (el.querySelector('.salir') as HTMLButtonElement).click();
    expect(fixture.componentInstance.salidas()).toBe(1);
  });
});
