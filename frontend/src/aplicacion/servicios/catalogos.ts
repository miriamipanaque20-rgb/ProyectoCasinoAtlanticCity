import { HttpClient } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable, shareReplay } from 'rxjs';
import { Categoria, Juego } from '../modelos/portal';

@Injectable({ providedIn: 'root' })
export class CatalogosServicio {
  private readonly http = inject(HttpClient);
  private readonly categorias$ = this.http.get<Categoria[]>('/api/v1/catalogos/categorias-caso').pipe(shareReplay(1));
  private readonly juegos$ = this.http.get<Juego[]>('/api/v1/catalogos/juegos').pipe(shareReplay(1));

  categorias(): Observable<Categoria[]> {
    return this.categorias$;
  }

  juegos(): Observable<Juego[]> {
    return this.juegos$;
  }
}
