"""Usuario de la sesión actual. Lo usan las dependencias de permisos (api) y los services."""

from dataclasses import dataclass

GERENCIA_SERVICIO_CLIENTE = "Servicio al Cliente"
GERENCIA_MARKETING = "Marketing"
GERENCIA_DESARROLLO_NEGOCIOS = "Desarrollo de Negocios"
GERENCIAS_AUTOMATIZACION = ("Operaciones", "TI")


@dataclass(frozen=True)
class UsuarioActual:
    id_usuario: int
    rol: str
    id_cliente: int | None = None
    id_empleado: int | None = None
    gerencia: str | None = None
    nombre: str | None = None

    @property
    def es_admin(self) -> bool:
        return self.rol == "Administrador"

    @property
    def es_servicio_cliente(self) -> bool:
        return self.es_admin or (self.rol == "Empleado" and self.gerencia == GERENCIA_SERVICIO_CLIENTE)

    @property
    def es_marketing(self) -> bool:
        return self.es_admin or (self.rol == "Empleado" and self.gerencia == GERENCIA_MARKETING)

    @property
    def es_reportes(self) -> bool:
        """Reportes (RF05): Desarrollo de Negocios, Marketing y Administrador."""
        return self.es_marketing or (self.rol == "Empleado" and self.gerencia == GERENCIA_DESARROLLO_NEGOCIOS)

    @property
    def es_automatizacion(self) -> bool:
        """Importación y exportación CSV (RF06): Operaciones, TI y Administrador."""
        return self.es_admin or (self.rol == "Empleado" and self.gerencia in GERENCIAS_AUTOMATIZACION)

    @property
    def descripcion(self) -> str:
        """Nombre visible para la bitácora: «Nombre (rol · gerencia)»."""
        detalle = self.gerencia if self.rol == "Empleado" and self.gerencia else self.rol
        return f"{self.nombre or 'Usuario ' + str(self.id_usuario)} ({detalle})"
