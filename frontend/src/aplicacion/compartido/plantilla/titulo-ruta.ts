import { inject } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import { ActivatedRouteSnapshot, NavigationEnd, Router } from '@angular/router';
import { filter, map, startWith } from 'rxjs';

/** Signal con el `data.miga` de la ruta hija más profunda (para la ubicación de la cabecera). */
export function migaRutaActual() {
  const router = inject(Router);
  const leer = () => {
    let ruta: ActivatedRouteSnapshot | null = router.routerState.snapshot.root;
    let miga = '';
    while (ruta) {
      miga = (ruta.data['miga'] as string | undefined) ?? miga;
      ruta = ruta.firstChild;
    }
    return miga;
  };
  return toSignal(
    router.events.pipe(
      filter((e) => e instanceof NavigationEnd),
      map(leer),
      startWith(leer()),
    ),
    { initialValue: '' },
  );
}
