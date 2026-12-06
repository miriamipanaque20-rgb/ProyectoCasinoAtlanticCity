import { bootstrapApplication } from '@angular/platform-browser';
import { configuracion } from './aplicacion/configuracion';
import { ComponenteRaiz } from './aplicacion/componente-raiz';

bootstrapApplication(ComponenteRaiz, configuracion)
  .catch((err) => console.error(err));
