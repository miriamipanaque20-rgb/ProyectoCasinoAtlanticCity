-- =====================================================================
-- desplegar.sql  (modo SQLCMD)
-- Despliega el modelo completo sobre una base ATLANTIC_CITY vacia.
-- Orden: esquema -> datos del modelo original -> migraciones -> procedimientos
-- -> datos de prueba de cada fase. Las migraciones se aplican sobre datos ya
-- cargados, como en un despliegue real, y convierten lo que haga falta.
--
-- Ejecutar desde la carpeta database/ (las rutas :r son relativas):
--   sqlcmd -S "(localdb)\MSSQLLocalDB" -d ATLANTIC_CITY -b -I -f 65001 -i desplegar.sql
-- -I (QUOTED_IDENTIFIER ON) es obligatorio: lo exigen los indices filtrados.
-- Al agregar un procedimiento almacenado, agregarlo tambien a la lista.
-- =====================================================================
:on error exit

PRINT '== Esquema';
GO
:r schema/001_esquema_base.sql

PRINT '== Datos del modelo original';
GO
:r seeds/001_datos_demo.sql

PRINT '== Migraciones';
GO
:r migrations/001_fase1.sql
:r migrations/002_fase2.sql
:r migrations/003_fase3.sql
:r migrations/004_codigo_canje.sql
:r migrations/005_cuentas_seguridad.sql
:r migrations/006_correcciones_promociones.sql
:r migrations/007_atencion_integracion.sql

PRINT '== Procedimientos almacenados';
GO
:r stored_procedures/usp_Catalogos_ListarGerencias.sql
:r stored_procedures/usp_Catalogos_ListarCategoriasIncidencia.sql
:r stored_procedures/usp_Catalogos_ListarJuegos.sql
:r stored_procedures/usp_Auth_ObtenerUsuarioPorCorreo.sql
:r stored_procedures/usp_Auth_ObtenerEmpleadoPorCodigo.sql
:r stored_procedures/usp_Auth_ObtenerEstadoUsuario.sql
:r stored_procedures/usp_Clientes_Registrar.sql
:r stored_procedures/usp_Clientes_Actualizar.sql
:r stored_procedures/usp_Clientes_ObtenerPerfil.sql
:r stored_procedures/usp_Clientes_ObtenerPorUsuario.sql
:r stored_procedures/usp_Clientes_Buscar.sql
:r stored_procedures/usp_Visitas_Registrar.sql
:r stored_procedures/usp_Visitas_ListarPorCliente.sql
:r stored_procedures/usp_Puntos_ObtenerSaldo.sql
:r stored_procedures/usp_Puntos_ListarMovimientos.sql
:r stored_procedures/usp_Promociones_ListarDisponibles.sql
:r stored_procedures/usp_Incidencias_Registrar.sql
:r stored_procedures/usp_Incidencias_CambiarEstado.sql
:r stored_procedures/usp_Incidencias_Comentar.sql
:r stored_procedures/usp_Incidencias_Reabrir.sql
:r stored_procedures/usp_Incidencias_Listar.sql
:r stored_procedures/usp_Incidencias_ListarPorCliente.sql
:r stored_procedures/usp_Incidencias_ObtenerDetalle.sql
:r stored_procedures/usp_Incidencias_ObtenerHistorial.sql
:r stored_procedures/usp_Incidencias_ObtenerResumen.sql
:r stored_procedures/usp_Adjuntos_ListarPorIncidencia.sql
:r stored_procedures/usp_Adjuntos_Obtener.sql
:r stored_procedures/usp_Segmentacion_Recalcular.sql
:r stored_procedures/usp_Segmentacion_UltimaEjecucion.sql
:r stored_procedures/usp_Segmentacion_Resumen.sql
:r stored_procedures/usp_Segmentacion_ListarClientes.sql
:r stored_procedures/usp_Promociones_ValidarDatos.sql
:r stored_procedures/usp_Promociones_AplicarTransiciones.sql
:r stored_procedures/usp_Promociones_Crear.sql
:r stored_procedures/usp_Promociones_Actualizar.sql
:r stored_procedures/usp_Promociones_Listar.sql
:r stored_procedures/usp_Promociones_Obtener.sql
:r stored_procedures/usp_Promociones_ActualizarEstados.sql
:r stored_procedures/usp_Promociones_Aprobar.sql
:r stored_procedures/usp_Promociones_Devolver.sql
:r stored_procedures/usp_Promociones_Suspender.sql
:r stored_procedures/usp_Promociones_Reactivar.sql
:r stored_procedures/usp_Canjes_Registrar.sql
:r stored_procedures/usp_Canjes_ListarPorCliente.sql
:r stored_procedures/usp_Canjes_ConsultarCodigo.sql
:r stored_procedures/usp_Canjes_UsarCodigo.sql
:r stored_procedures/usp_Auth_RegistrarIntento.sql
:r stored_procedures/usp_Usuarios_ObtenerCredencial.sql
:r stored_procedures/usp_Usuarios_CambiarPassword.sql
:r stored_procedures/usp_Usuarios_CambiarEstado.sql
:r stored_procedures/usp_Empleados_Listar.sql
:r stored_procedures/usp_Empleados_Registrar.sql
:r stored_procedures/usp_Auditoria_Registrar.sql
:r stored_procedures/usp_Auditoria_Listar.sql
:r stored_procedures/usp_Clientes_RegistrarConsentimiento.sql
:r stored_procedures/usp_Notificaciones_ListarPorUsuario.sql
:r stored_procedures/usp_Notificaciones_ContarNoLeidas.sql
:r stored_procedures/usp_Notificaciones_MarcarLeidas.sql
:r stored_procedures/usp_Marketing_Resumen.sql
:r stored_procedures/usp_Comprobantes_Registrar.sql
:r stored_procedures/usp_Comprobantes_ListarPorCliente.sql
:r stored_procedures/usp_Comprobantes_Anular.sql
:r stored_procedures/usp_Puntos_Ajustar.sql
:r stored_procedures/usp_Comprobantes_RegistrarPorDni.sql
:r stored_procedures/usp_Clientes_ImportarFila.sql
:r stored_procedures/usp_Clientes_Activar.sql
:r stored_procedures/usp_Exportacion_Clientes.sql
:r stored_procedures/usp_Exportacion_Promociones.sql
:r stored_procedures/usp_Reportes_ClientesActivos.sql
:r stored_procedures/usp_Reportes_Promociones.sql

PRINT '== Datos de prueba';
GO
:r seeds/002_datos_demo_fase2.sql
:r seeds/003_datos_demo_fase3.sql
:r seeds/900_sincronizar_secuencias.sql

PRINT '== Despliegue completo';
GO
