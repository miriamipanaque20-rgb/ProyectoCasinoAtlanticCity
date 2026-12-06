# Frontend: portal web de Atlantic City

Esta es la aplicación web que ven los clientes y los empleados del casino. Está hecha con
[Angular](https://angular.dev) (TypeScript) y obtiene los datos de la API del backend (`../backend`).

## Cómo ejecutarlo

Requisitos: Node.js y el backend funcionando en `http://localhost:8000`.

```bash
npm install     # instala las dependencias (solo la primera vez)
npm start       # abre el portal en http://localhost:4200
npm test        # ejecuta las pruebas
npm run build   # genera la versión para publicar en la carpeta dist/
```

Durante el desarrollo, las llamadas a `/api` se envían al backend (lo configura `proxy.conf.json`).

## Cómo está organizado

Todo el código está en `src/aplicacion/`. Cada pantalla se compone de hasta tres archivos con el mismo nombre:

- `.ts`: la lógica (qué datos carga y qué pasa al hacer clic).
- `.html`: lo que se muestra.
- `.scss`: los estilos.

Si una pantalla es pequeña, el HTML y los estilos están dentro del mismo `.ts`.

```
src/
├── index.html                 Página base que carga la aplicación
├── arranque.ts                Punto de arranque
├── estilos.scss               Estilos generales
├── estilos/_variables.scss    Colores, tipografías y espacios del diseño
└── aplicacion/
    ├── componente-raiz.ts     Componente principal (dentro de él se muestran todas las pantallas)
    ├── configuracion.ts       Configuración general (rutas, conexión con la API)
    ├── rutas.ts               Mapa de direcciones: qué pantalla abre cada URL y quién puede verla
    │
    ├── modulos/               Las pantallas, agrupadas por área del casino
    ├── compartido/            Piezas reutilizadas por varias áreas
    ├── servicios/             Llamadas a la API del backend
    ├── modelos/               Forma de los datos que llegan del backend
    ├── sesion/                Inicio de sesión y permisos
    └── pruebas/               Pruebas automáticas
```
### `modulos/`: una carpeta por área

| Carpeta | Quién la usa | Qué contiene |
|---|---|---|
| `ingreso/` | Todos | Pantalla para iniciar sesión |
| `cuenta/` | Todos | Cambio de contraseña |
| `cliente/` | Clientes | Inicio, puntos, promociones, códigos de canje, mis datos y soporte |
| `servicio-cliente/` | Servicio al Cliente | Clientes, perfil, casos (quejas y solicitudes) |
| `marketing/` | Marketing | Promociones y segmentos de clientes |
| `reportes/` | Desarrollo de Negocios y Marketing | Reportes de clientes activos y de promociones |
| `automatizacion/` | Operaciones y TI | Importación y exportación de archivos CSV |
| `administracion/` | Administrador | Empleados y bitácora de auditoría |
| `gerencia/` | RRHH | Panel de la gerencia |

Dentro de cada área se repite el mismo orden:

- `paginas/`: cada pantalla completa (por ejemplo, `cliente/paginas/promociones.ts`).
- `componentes/`: partes que se repiten dentro de las pantallas (una tarjeta, una tabla).
- `<area>.rutas.ts`: las direcciones del área (por ejemplo, `/cliente/promociones`).
- `<area>.servicio.ts`: las llamadas al backend que usa el área.
- `<area>-contenedor.ts`: el marco común del área (menú y encabezado) dentro del cual se muestran sus páginas.

### `compartido/`

- `plantilla/`: la plantilla del portal (`plantilla-portal`: menú lateral y cabecera), los iconos y el título de cada pantalla.
- `componentes/`: paginador, insignia de estado y tarjeta de dato.
- `casos/`: formulario y vista de un caso, usados por los clientes y por Servicio al Cliente.

### `servicios/`, `modelos/` y `sesion/`

- `servicios/`: funciones que llaman a la API (ingreso, catálogos, casos, adjuntos, descargas) y el manejo de errores.
- `modelos/`: describen los datos que intercambian el frontend y el backend. Coinciden con `backend/aplicacion/esquemas`.
- `sesion/`: guarda la sesión del usuario (`sesion.servicio.ts`), agrega el token de acceso a cada llamada (`agregar-token.ts`) y decide quién puede entrar a cada área (`permisos.ts`).

### `pruebas/`

Cada archivo `*.prueba.ts` prueba una parte del portal y su nombre indica cuál (por ejemplo, `codigos-canje.prueba.ts`). Se ejecutan con `npm test`.

## Cómo seguir el recorrido de una pantalla

Ejemplo: la página de promociones del cliente (`/cliente/promociones`).

1. `rutas.ts` envía todo lo que empieza por `/cliente` al área `modulos/cliente/`, solo si el usuario es cliente (`sesion/permisos.ts`).
2. `modulos/cliente/cliente.rutas.ts` indica que `promociones` abre `paginas/promociones.ts`.
3. La página pide los datos a `portal-cliente.servicio.ts`, que llama al backend.
4. Los datos tienen la forma definida en `modelos/portal.ts`.
