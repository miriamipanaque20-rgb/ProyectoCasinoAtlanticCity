import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { ComponenteRaiz } from '../componente-raiz';

describe('ComponenteRaiz', () => {
  it('se crea con el enrutador', async () => {
    await TestBed.configureTestingModule({ imports: [ComponenteRaiz], providers: [provideRouter([])] }).compileComponents();
    const fixture = TestBed.createComponent(ComponenteRaiz);
    expect(fixture.componentInstance).toBeTruthy();
  });
});
