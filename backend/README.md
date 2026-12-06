# Backend: API de Atlantic City

Servicio web que usan el portal (`../frontend`) y la caja del casino. Está hecho en Python con
[FastAPI](https://fastapi.tiangolo.com) y guarda los datos en SQL Server (`../database`).

## Cómo ejecutarlo

Requisitos: Python 3.12 o superior, el **ODBC Driver 18 for SQL Server** y la base de datos creada
(ver `../database/README.md`).

En PowerShell, desde la carpeta `backend`:

```powershell
python -m venv .venv                          # entorno virtual (solo la primera vez)
.venv\Scripts\pip install -r requirements.txt
copy .env.example .env                         # luego completar SECRET_KEY y CLAVE_API_EXTERNA
.venv\Scripts\uvicorn aplicacion.principal:app --reload
```

La API queda en `http://localhost:8000/api/v1` y su documentación interactiva en `http://localhost:8000/docs`.

Para generar una clave aleatoria para `SECRET_KEY` o `CLAVE_API_EXTERNA`:

```powershell
.venv\Scripts\python -c "import secrets; print(secrets.token_urlsafe(32))"
```

## Cómo está organizado

El backend sigue una arquitectura por capas. Cada petición pasa por ellas en este orden:

```
rutas  →  servicios  →  repositorios  →  procedimientos almacenados (SQL Server)
```

- **rutas** reciben la petición HTTP, comprueban la sesión y los permisos, y devuelven la respuesta.
- **servicios** aplican las reglas del negocio (por ejemplo, cuándo se puede reabrir un caso).
- **repositorios** llaman a los procedimientos almacenados. El backend no escribe SQL directo ni usa ORM.

```
backend/
├── aplicacion/
│   ├── principal.py        Crea la aplicación: middlewares, manejo de errores y rutas
│   ├── nucleo/             Piezas generales que usa todo el backend
│   ├── rutas/              Puntos de entrada de la API, un archivo por área
│   ├── servicios/          Reglas del negocio
│   ├── repositorios/       Acceso a la base de datos
│   └── esquemas/           Forma de los datos que entran y salen de la API
├── pruebas/                Pruebas automáticas
├── scripts/                Herramientas de apoyo
├── almacenamiento/         Archivos adjuntos que suben los usuarios
├── .env.example            Plantilla de la configuración
├── requirements.txt        Dependencias de Python
└── pyproject.toml          Configuración de pytest y ruff
```

### `nucleo/`

| Archivo | Qué hace |
|---|---|
| `configuracion.py` | Lee la configuración del archivo `.env` |
| `base_datos.py` | Abre la conexión con SQL Server y ejecuta los procedimientos almacenados |
| `seguridad.py` | Cifrado de contraseñas (bcrypt) y tokens de sesión (JWT) |
| `sesion.py` | Datos del usuario que tiene la sesión abierta |
| `errores.py` | Convierte los errores de SQL Server en respuestas HTTP con mensajes claros |
| `tareas_programadas.py` | Tarea diaria: recalcula los segmentos de clientes y actualiza el estado de las promociones |

### `rutas/`

Cada archivo agrupa las direcciones de un área. `registro.py` las reúne todas y `dependencias.py`
define los permisos (qué perfil puede usar cada ruta).

| Archivo | Dirección | Quién la usa |
|---|---|---|
| `estado.py` | `/api/v1/health` | Monitoreo: indica si el servicio está activo |
| `autenticacion.py` | `/api/v1/auth` | Todos: ingreso y cambio de contraseña |
| `portal_cliente.py` | `/api/v1/mi` | Clientes: sus puntos, promociones, códigos, casos y datos |
| `clientes.py` | `/api/v1/clientes` | Servicio al Cliente y Administrador |
| `casos.py` | `/api/v1/casos` | Servicio al Cliente y Administrador |
| `adjuntos.py` | `/api/v1/adjuntos` | Descarga protegida de archivos adjuntos |
| `catalogos.py` | `/api/v1/catalogos` | Listas de apoyo (juegos, categorías, gerencias) |
| `marketing.py` | `/api/v1/marketing` | Marketing: resumen y segmentación |
| `promociones.py` | `/api/v1/promociones` | Marketing (crea) y Administrador (aprueba) |
| `reportes.py` | `/api/v1/reportes` | Desarrollo de Negocios, Marketing y Administrador |
| `automatizacion.py` | `/api/v1/automatizacion` | Operaciones y TI: importación y exportación de CSV |
| `sistemas_externos.py` | `/api/v1/externo` | La caja: valida códigos de canje con la cabecera `X-API-Key` |
| `administracion.py` | `/api/v1/admin` | Administrador: empleados y bitácora de auditoría |

### `servicios/`, `repositorios/` y `esquemas/`

Usan los mismos nombres de área que `rutas/` (por ejemplo, `casos.py` existe en las tres carpetas).
Además, en `servicios/` hay módulos de apoyo:

- `auditoria.py`: registra las acciones sensibles en la bitácora.
- `archivos.py`: valida y guarda los adjuntos (PDF, JPG o PNG de hasta 5 MB).
- `privacidad.py`: oculta parte del DNI y del teléfono según quién consulta.
- `paginacion.py`: divide los listados en páginas.

En `esquemas/`, las clases que terminan en `Entrada` describen lo que recibe la API y las que terminan en
`Salida`, lo que devuelve.

## Pruebas

```powershell
.venv\Scripts\python -m pytest            # todas las pruebas
.venv\Scripts\python -m ruff check .      # revisión de estilo
```

- `pruebas/prueba_*.py` simulan la base de datos, así que no la necesitan.
- `pruebas/integracion/` usan la base local real con los datos de demostración. Si la base no está disponible,
  se omiten. Algunas escriben datos; para volver a los datos limpios: `..\database\desplegar_local.ps1 -Recrear`.

## Scripts

- `scripts/generar_hash.py`: genera el hash de una contraseña para los datos de prueba.
- `scripts/prueba_carga.py`: mide el tiempo de respuesta con varios usuarios a la vez.
