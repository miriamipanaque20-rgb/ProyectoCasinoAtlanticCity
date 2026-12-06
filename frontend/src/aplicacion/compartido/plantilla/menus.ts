import { OpcionMenu } from './plantilla-portal';

export const MENU_SERVICIO_CLIENTE: OpcionMenu[] = [
  { ruta: '/servicio-cliente/resumen', etiqueta: 'Resumen', icono: 'inicio' },
  { ruta: '/servicio-cliente/casos', etiqueta: 'Casos', icono: 'casos' },
  { ruta: '/servicio-cliente/clientes', etiqueta: 'Clientes', icono: 'clientes' },
];

export const MENU_MARKETING: OpcionMenu[] = [
  { ruta: '/marketing/resumen', etiqueta: 'Resumen', icono: 'inicio' },
  { ruta: '/marketing/promociones', etiqueta: 'Promociones', icono: 'promociones' },
  { ruta: '/marketing/segmentos', etiqueta: 'Segmentos', icono: 'segmentos' },
  { ruta: '/reportes/clientes-activos', etiqueta: 'Reportes', icono: 'reportes' },
];

export const MENU_DESARROLLO_NEGOCIOS: OpcionMenu[] = [
  { ruta: '/reportes/clientes-activos', etiqueta: 'Reportes', icono: 'reportes' },
];

export const MENU_AUTOMATIZACION: OpcionMenu[] = [
  { ruta: '/automatizacion/archivos', etiqueta: 'Archivos', icono: 'archivos' },
];

/** El Administrador accede a todo: un solo menú, sin importar en qué sección esté. */
export const MENU_ADMINISTRADOR: OpcionMenu[] = [
  ...MENU_SERVICIO_CLIENTE,
  { ruta: '/marketing/promociones', etiqueta: 'Promociones', icono: 'promociones' },
  { ruta: '/marketing/segmentos', etiqueta: 'Segmentos', icono: 'segmentos' },
  { ruta: '/reportes/clientes-activos', etiqueta: 'Reportes', icono: 'reportes' },
  { ruta: '/automatizacion/archivos', etiqueta: 'Automatización', icono: 'archivos' },
  { ruta: '/administracion/empleados', etiqueta: 'Empleados', icono: 'clientes' },
  { ruta: '/administracion/auditoria', etiqueta: 'Auditoría', icono: 'historial' },
];
