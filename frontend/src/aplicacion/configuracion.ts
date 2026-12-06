import { registerLocaleData } from '@angular/common';
import { provideHttpClient, withInterceptors } from '@angular/common/http';
import localeEsPe from '@angular/common/locales/es-PE';
import { ApplicationConfig, LOCALE_ID, provideBrowserGlobalErrorListeners } from '@angular/core';
import { provideRouter, withComponentInputBinding } from '@angular/router';
import { rutas } from './rutas';
import { agregarToken } from './sesion/agregar-token';

registerLocaleData(localeEsPe);

export const configuracion: ApplicationConfig = {
  providers: [
    provideBrowserGlobalErrorListeners(),
    provideRouter(rutas, withComponentInputBinding()),
    provideHttpClient(withInterceptors([agregarToken])),
    { provide: LOCALE_ID, useValue: 'es-PE' },
  ],
};
