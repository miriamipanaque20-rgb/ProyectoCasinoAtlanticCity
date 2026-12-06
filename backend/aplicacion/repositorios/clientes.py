from typing import Any

import pyodbc

from aplicacion.nucleo.base_datos import ejecutar, ejecutar_uno


def registrar(
    conn: pyodbc.Connection,
    *,
    dni: str,
    nombres: str,
    apellidos: str,
    telefono: str,
    correo: str,
    password_hash: str,
    dni_referente: str | None,
    consentimiento: bool = False,
) -> dict[str, Any]:
    fila = ejecutar_uno(
        conn,
        "dbo.usp_Clientes_Registrar",
        dni=dni,
        nombres=nombres,
        apellidos=apellidos,
        telefono=telefono,
        correo=correo,
        password_hash=password_hash,
        dni_referente=dni_referente,
        consentimiento=consentimiento,
    )
    assert fila is not None
    return fila


def actualizar(
    conn: pyodbc.Connection, id_cliente: int, *, nombres: str, apellidos: str, telefono: str, correo: str
) -> None:
    ejecutar(
        conn,
        "dbo.usp_Clientes_Actualizar",
        id_cliente=id_cliente,
        nombres=nombres,
        apellidos=apellidos,
        telefono=telefono,
        correo=correo,
    )


def buscar(conn: pyodbc.Connection, texto: str | None, pagina: int, tamano: int) -> list[dict[str, Any]]:
    return ejecutar(conn, "dbo.usp_Clientes_Buscar", texto=texto, pagina=pagina, tamano=tamano)


def obtener_perfil(conn: pyodbc.Connection, id_cliente: int) -> dict[str, Any] | None:
    return ejecutar_uno(conn, "dbo.usp_Clientes_ObtenerPerfil", id_cliente=id_cliente)


def registrar_visita(
    conn: pyodbc.Connection, id_cliente: int, id_empleado: int | None, id_juego: int | None
) -> dict[str, Any]:
    fila = ejecutar_uno(
        conn, "dbo.usp_Visitas_Registrar", id_cliente=id_cliente, id_empleado=id_empleado, id_juego=id_juego
    )
    assert fila is not None
    return fila


def listar_visitas(conn: pyodbc.Connection, id_cliente: int, pagina: int, tamano: int) -> list[dict[str, Any]]:
    return ejecutar(conn, "dbo.usp_Visitas_ListarPorCliente", id_cliente=id_cliente, pagina=pagina, tamano=tamano)


def importar_fila(
    conn: pyodbc.Connection, *, dni: str, nombres: str, apellidos: str, telefono: str, correo: str
) -> dict[str, Any]:
    """Crea (usuario Inactivo) o actualiza un cliente por DNI. Cada llamada es una transacción."""
    fila = ejecutar_uno(
        conn,
        "dbo.usp_Clientes_ImportarFila",
        dni=dni,
        nombres=nombres,
        apellidos=apellidos,
        telefono=telefono,
        correo=correo,
    )
    assert fila is not None
    return fila


def activar(conn: pyodbc.Connection, id_cliente: int, password_hash: str) -> None:
    ejecutar(conn, "dbo.usp_Clientes_Activar", id_cliente=id_cliente, password_hash=password_hash)


def registrar_consentimiento(conn: pyodbc.Connection, id_cliente: int) -> None:
    ejecutar(conn, "dbo.usp_Clientes_RegistrarConsentimiento", id_cliente=id_cliente)
