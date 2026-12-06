"""Genera `datos_un_anio.sql`: datos de demostración como si el portal hubiera funcionado un año.

Uso (desde la raíz del repositorio):
    python database/seeds/generar_datos_un_anio.py

El SQL resultante se carga con `.\\database\\desplegar_local.ps1 -Recrear -DatosAnio`, después de los
datos demo de cada fase. No forma parte del despliegue normal: las pruebas de humo y de integración
esperan solo los datos demo.

Reglas que respeta (Anexo 6 del documento v2):
- Puntos: bono de bienvenida +100, +50 por visita (una por día), +1 por cada S/ 10 de consumo,
  +200 al referente en la primera visita del referido, canjes que descuentan los puntos requeridos.
- El saldo nunca queda negativo y cada cliente canjea una promoción una sola vez, dentro de sus cupos.
- Segmentos: recalculados a diario con visitas y gasto de los últimos 90 días (VIP 24 / S/ 20,000,
  Oro 12 / S/ 8,000, Plata 4 / S/ 2,000); se guarda el historial y una ejecución automática por día.
- Promociones creadas por Marketing (EMP003) y aprobadas por el Administrador; al activarse avisan a
  los clientes de sus segmentos; los canjes solo los hacen clientes del segmento en esa fecha.
- Casos con número AC-####, historial de estados y respuesta obligatoria al resolver.

Todas las fechas son relativas al día en que se carga el script (DATEADD sobre la fecha de hoy).
Usa una semilla fija: generar dos veces produce el mismo archivo.
"""

from __future__ import annotations

import random
from dataclasses import dataclass, field
from pathlib import Path

SEMILLA = 2026
DIAS = 365
SALIDA = Path(__file__).with_name("datos_un_anio.sql")
HASH_DEMO = "$2b$12$GnbW52jm.WaH.mj4mBrtBeJWk3rXZIQVm20QPrgi0.iafbbsiW2Cu"  # Demo2026!

rnd = random.Random(SEMILLA)

NOMBRES_M = ["Luis", "Jorge", "Carlos", "Miguel", "José", "Juan", "Pedro", "Ricardo", "Fernando", "Andrés", "Diego",
             "Raúl", "Óscar", "Víctor", "Eduardo", "Martín", "Renzo", "Gonzalo", "Alberto", "Sergio", "Manuel", "César",
             "Hugo", "Iván", "Javier", "Rodrigo", "Gustavo", "Álvaro", "Enrique", "Walter"]
NOMBRES_F = ["María", "Ana", "Lucía", "Rosa", "Carmen", "Patricia", "Sofía", "Valeria", "Daniela", "Gabriela",
             "Andrea", "Claudia", "Mónica", "Fiorella", "Milagros", "Elena", "Silvia", "Paola", "Verónica", "Julia",
             "Katherine", "Diana", "Liliana", "Natalia", "Pilar", "Teresa", "Ximena", "Camila", "Isabel", "Susana"]
APELLIDOS = ["Quispe", "Flores", "Sánchez", "Rodríguez", "García", "Mendoza", "Torres", "Ramírez", "Chávez", "Vargas",
             "Castillo", "Rojas", "Huamán", "Gutiérrez", "Díaz", "Salazar", "Espinoza", "Romero", "Paredes", "Morales",
             "Vásquez", "Cruz", "Herrera", "Ríos", "Medina", "Aguilar", "Silva", "Reyes", "Castro", "Ortiz", "Navarro",
             "Cárdenas", "Delgado", "Soto", "Ponce", "Valdivia", "Zapata", "Benavides", "Alarcón", "Peña"]

JUEGOS = {"Ruleta": 1, "Blackjack": 2, "Poker": 3}

# Perfil de actividad: visitas por semana, probabilidad de comprobante por visita y rango del total (S/)
PERFILES = {
    "vip": (2.6, 0.85, (350, 1300)),
    "oro": (1.15, 0.65, (180, 700)),
    "plata": (0.5, 0.45, (90, 380)),
    "bronce": (0.13, 0.3, (30, 220)),
}
PROB_CANJE = {"VIP": 0.65, "Oro": 0.5, "Plata": 0.38, "Bronce": 0.22}
SEGMENTOS = ["Bronce", "Plata", "Oro", "VIP"]


def segmento_para(visitas: int, gasto: float) -> str:
    if visitas >= 24 or gasto >= 20000:
        return "VIP"
    if visitas >= 12 or gasto >= 8000:
        return "Oro"
    if visitas >= 4 or gasto >= 2000:
        return "Plata"
    return "Bronce"


def q(texto: str | None) -> str:
    """Literal SQL Unicode."""
    if texto is None:
        return "NULL"
    return "N'" + texto.replace("'", "''") + "'"


def sin_tildes(s: str) -> str:
    tabla = str.maketrans("áéíóúÁÉÍÓÚñÑ", "aeiouAEIOUnN")
    return s.translate(tabla)


@dataclass
class Cliente:
    dni: str
    nombres: str
    apellidos: str
    telefono: str
    correo: str
    d_reg: int
    perfiles: list[tuple[int, str]]  # (desde_dia_atras, perfil): cambia de comportamiento durante el año
    juego: str
    estado: str = "Activo"
    dni_ref: str | None = None
    visitas: list[tuple[int, int, str, str]] = field(default_factory=list)  # (d, minuto, juego, empleado)
    comprobantes: list[tuple[str, str, int, int, float]] = field(default_factory=list)  # tipo, numero, d, m, total
    movimientos: list[tuple[int, int, int]] = field(default_factory=list)  # (d, m, puntos) para el saldo
    segmento_dia: dict[int, str] = field(default_factory=dict)

    def perfil_en(self, d: int) -> str:
        actual = self.perfiles[0][1]
        for desde, perfil in self.perfiles:
            if d <= desde:
                actual = perfil
        return actual


def clave(d: int, m: int) -> tuple[int, int]:
    """Orden cronológico: más días atrás es antes."""
    return (-d, m)


# ---------------------------------------------------------------- clientes
def generar_clientes() -> list[Cliente]:
    cupos = [("vip", 12), ("oro", 28), ("plata", 52), ("bronce", 68)]
    clientes: list[Cliente] = []
    dnis: set[str] = set()
    correos: set[str] = set()
    for perfil, cantidad in cupos:
        for _ in range(cantidad):
            mujer = rnd.random() < 0.48
            nombre = rnd.choice(NOMBRES_F if mujer else NOMBRES_M)
            ap = f"{rnd.choice(APELLIDOS)} {rnd.choice(APELLIDOS)}"
            dni = str(rnd.randint(40_000_000, 48_999_999))
            while dni in dnis:
                dni = str(rnd.randint(40_000_000, 48_999_999))
            dnis.add(dni)
            base = sin_tildes(f"{nombre}.{ap.split()[0]}").lower()
            correo = f"{base}@correo.pe"
            n = 2
            while correo in correos:
                correo = f"{base}{n}@correo.pe"
                n += 1
            correos.add(correo)
            # Los perfiles altos suelen ser socios antiguos
            d_reg = rnd.randint(200, DIAS) if perfil in ("vip", "oro") else rnd.randint(25, DIAS)
            perfiles = [(d_reg, perfil)]
            # Un tercio cambia de comportamiento a mitad de año: genera historial de segmentos
            if rnd.random() < 0.33 and d_reg > 120:
                orden = ["bronce", "plata", "oro", "vip"]
                i = orden.index(perfil)
                otro = orden[max(0, min(3, i + rnd.choice([-1, 1])))]
                perfiles = [(d_reg, otro), (rnd.randint(60, d_reg - 40), perfil)]
            juego = rnd.choices(list(JUEGOS), weights=[0.45, 0.35, 0.2])[0]
            telefono = "9" + "".join(str(rnd.randint(0, 9)) for _ in range(8))
            clientes.append(Cliente(dni, nombre, ap, telefono, correo, d_reg, perfiles, juego))
    # Referidos: un cliente registrado después de su referente
    for c in rnd.sample(clientes, 24):
        candidatos = [r for r in clientes if r.d_reg > c.d_reg + 5 and r is not c]
        if candidatos:
            c.dni_ref = rnd.choice(candidatos).dni
    # Clientes importados por CSV hace pocos días: sin acceso hasta que Servicio al Cliente los active
    for i in range(6):
        dni = str(47_100_000 + i * 731)
        nombre = rnd.choice(NOMBRES_F + NOMBRES_M)
        ap = f"{rnd.choice(APELLIDOS)} {rnd.choice(APELLIDOS)}"
        correo = sin_tildes(f"{nombre}.{ap.split()[0]}.imp{i + 1}").lower() + "@correo.pe"
        telefono = "9" + "".join(str(rnd.randint(0, 9)) for _ in range(8))
        clientes.append(Cliente(dni, nombre, ap, telefono, correo, rnd.randint(1, 6), [(DIAS, "bronce")],
                                "Ruleta", estado="Inactivo"))
    return clientes


# ---------------------------------------------------------------- visitas, comprobantes y puntos
def generar_actividad(clientes: list[Cliente]) -> None:
    correlativo = {"Boleta": 1, "Factura": 1}
    por_dni = {c.dni: c for c in clientes}
    for c in clientes:
        c.movimientos.append((c.d_reg, 600, 100))  # bono de bienvenida a las 10:00 del día de registro
        if c.estado != "Activo":
            continue
        for d in range(c.d_reg, 0, -1):
            visitas_semana, prob_comp, (minimo, maximo) = PERFILES[c.perfil_en(d)]
            # Fines de semana con más afluencia
            dia_semana = d % 7
            factor = 1.6 if dia_semana in (0, 1) else 0.85
            if rnd.random() >= visitas_semana / 7 * factor:
                continue
            m = rnd.randint(14 * 60, 23 * 60 + 30) if d != c.d_reg else rnd.randint(15 * 60, 22 * 60)
            juego = c.juego if rnd.random() < 0.7 else rnd.choice(list(JUEGOS))
            empleado = "EMP002" if rnd.random() < 0.75 else "EMP001"
            c.visitas.append((d, m, juego, empleado))
            c.movimientos.append((d, m, 50))
            if rnd.random() < prob_comp:
                tipo = "Factura" if rnd.random() < 0.12 else "Boleta"
                serie = "F002" if tipo == "Factura" else "B002"
                numero = f"{serie}-{correlativo[tipo]:06d}"
                correlativo[tipo] += 1
                total = round(rnd.uniform(minimo, maximo), 2)
                mc = min(m + rnd.randint(30, 150), 23 * 60 + 59)
                c.comprobantes.append((tipo, numero, d, mc, total))
                if int(total // 10) > 0:
                    c.movimientos.append((d, mc, int(total // 10)))
    # +200 al referente en la primera visita del referido
    for c in clientes:
        if c.dni_ref and c.visitas:
            d, m, _, _ = max(c.visitas, key=lambda v: (v[0], -v[1]))
            por_dni[c.dni_ref].movimientos.append((d, m, 200))


def calcular_segmentos(clientes: list[Cliente]) -> list[tuple[int, int, int]]:
    """Recalcula cada día (días 365 a 1) y devuelve las ejecuciones (d, evaluados, cambios)."""
    ejecuciones = []
    previo: dict[str, str] = {}
    for d in range(DIAS, 0, -1):
        evaluados = cambios = 0
        for c in clientes:
            if c.d_reg < d:
                continue
            if c.d_reg == d:
                previo[c.dni] = "Bronce"
                c.segmento_dia[d] = "Bronce"
                continue
            evaluados += 1
            visitas = sum(1 for (dv, *_r) in c.visitas if d <= dv <= d + 90)
            gasto = sum(t for (_tp, _n, dv, _m, t) in c.comprobantes if d <= dv <= d + 90)
            seg = segmento_para(visitas, gasto)
            if seg != previo[c.dni]:
                cambios += 1
            previo[c.dni] = seg
            c.segmento_dia[d] = seg
        ejecuciones.append((d, evaluados + 4, cambios))  # +4: clientes de los datos demo
    return ejecuciones


# ---------------------------------------------------------------- promociones, canjes y avisos
@dataclass
class Promocion:
    codigo: str
    nombre: str
    descripcion: str
    descuento: int
    puntos: int
    cupos: int
    d_ini: int
    d_fin: int  # puede ser negativo (termina en el futuro)
    segmentos: list[str]
    estado: str = ""
    observacion: str | None = None
    canjes: list[tuple[str, int, int]] = field(default_factory=list)


PROMOCIONES = [
    ("CAMP01", "Bienvenida de verano", "Bebida de cortesía en el bar principal durante tu visita.", 100, 150, 120, 350, 320, ["Plata", "Oro", "VIP"]),
    ("CAMP02", "Noche de blackjack", "20% en tu primera mano de la noche en mesas de blackjack.", 20, 300, 80, 315, 285, ["Oro", "VIP"]),
    ("CAMP03", "Cena para dos", "Cena para dos personas en el restaurante del casino.", 50, 700, 40, 290, 240, ["VIP"]),
    ("CAMP04", "Martes de ruleta", "Fichas de bonificación los martes en la ruleta.", 15, 200, 150, 260, 200, ["Plata", "Oro"]),
    ("CAMP05", "Aniversario Atlantic City", "Sorteo de premios y regalo de aniversario para socios.", 10, 0, 300, 220, 190, ["Bronce", "Plata", "Oro", "VIP"]),
    ("CAMP06", "Torneo de poker", "Inscripción con descuento al torneo mensual de poker.", 30, 400, 60, 185, 150, ["Oro", "VIP"]),
    ("CAMP07", "Fiestas patrias", "Cóctel y show en vivo por fiestas patrias.", 25, 120, 200, 140, 115, ["Bronce", "Plata", "Oro", "VIP"]),
    ("CAMP08", "Estacionamiento sin costo", "Estacionamiento gratuito durante todo el mes.", 100, 80, 250, 110, 80, ["Plata", "Oro", "VIP"]),
    ("CAMP09", "Primavera VIP", "Acceso a la sala privada con servicio de bar incluido.", 40, 600, 30, 75, 40, ["VIP"]),
    ("CAMP10", "Vuelve a jugar", "Puntos de regreso para socios que no visitan hace tiempo.", 10, 50, 180, 50, -20, ["Bronce", "Plata"]),
    ("CAMP11", "Cóctel Oro de fin de año", "Cóctel de bienvenida para socios Oro y VIP.", 100, 250, 15, 30, -25, ["Oro", "VIP"]),
    ("CAMP12", "Noche de gala navideña", "Entrada a la gala navideña con cena incluida.", 60, 500, 70, -12, -40, ["Oro", "VIP"]),
]


def generar_promociones(clientes: list[Cliente]) -> list[Promocion]:
    promos = [Promocion(*p) for p in PROMOCIONES]
    # Una propuesta de Marketing devuelta por el Administrador, para mostrar la revisión
    promos.append(Promocion("CAMP13", "Martes de poker", "Fichas extra en las mesas de poker los martes.", 15, 150,
                            100, -20, -50, ["Plata", "Oro"], estado="Borrador",
                            observacion="Revisa los puntos requeridos: 150 puntos es poco para este beneficio."))
    candidatos = []
    for p in promos:
        if p.estado == "Borrador" or p.d_ini < 1:
            continue
        hasta = max(p.d_fin, 1)
        for c in clientes:
            if c.estado != "Activo":
                continue
            desde = min(p.d_ini, c.d_reg)
            if desde < hasta:
                continue
            d = rnd.randint(hasta, desde)
            seg = c.segmento_dia.get(d)
            if seg not in p.segmentos:
                continue
            # La CAMP11 es muy popular: se agota
            prob = 0.95 if p.codigo == "CAMP11" else PROB_CANJE[seg]
            if rnd.random() < prob:
                candidatos.append((clave(d, rnd.randint(9 * 60, 23 * 60)), d, p, c))
    candidatos.sort(key=lambda x: x[0])
    for k, d, p, c in candidatos:
        m = k[1]
        if len(p.canjes) >= p.cupos or any(dn == c.dni for dn, _, _ in p.canjes):
            continue
        saldo = sum(pts for (dm, mm, pts) in c.movimientos if clave(dm, mm) < k)
        if saldo < p.puntos:
            continue
        p.canjes.append((c.dni, d, m))
        if p.puntos > 0:
            c.movimientos.append((d, m, -p.puntos))
    for p in promos:
        if p.estado == "Borrador":
            continue
        if p.d_ini < 0:
            p.estado = "Aprobada"
        elif len(p.canjes) >= p.cupos:
            p.estado = "Agotada"
        elif p.d_fin >= 1:
            p.estado = "Finalizada"
        else:
            p.estado = "Activa"
    return promos


# ---------------------------------------------------------------- códigos de canje
# Generador aparte: agregar los códigos no cambia el resto de los datos simulados
rnd_codigos = random.Random(SEMILLA + 1)
ALFABETO_CODIGO = "23456789ABCDEFGHJKMNPQRSTUVWXYZ"  # sin 0, O, 1, I ni L (igual que usp_Canjes_Registrar)
_codigos_usados: set[str] = set()
_tickets = iter(range(10_001, 99_999))


def nuevo_codigo() -> str:
    while True:
        c = "".join(rnd_codigos.choice(ALFABETO_CODIGO) for _ in range(8))
        codigo = f"AC-{c[:4]}-{c[4:]}"
        if codigo not in _codigos_usados:
            _codigos_usados.add(codigo)
            return codigo


def usos_de_canjes(p: "Promocion") -> list[tuple[str, int | None, int | None, str | None]]:
    """Código de cada canje y si la caja ya lo usó (día y minuto de uso, referencia del ticket).

    Promociones terminadas: la mayoría de códigos se usó y el resto quedó Vencido. Promociones activas:
    los códigos de hace más de una semana suelen estar usados y los recientes, Disponibles.
    """
    resultado = []
    for _dni, d, m in p.canjes:
        terminada = p.d_fin >= 1
        prob_uso = 0.85 if terminada else (0.7 if d > 7 else 0.2)
        if rnd_codigos.random() < prob_uso:
            ultimo_dia = max(p.d_fin, 1)  # se usa antes del fin de la promoción y nunca en el futuro
            d_uso = max(d - rnd_codigos.randint(0, 6), ultimo_dia)
            m_uso = min(m + rnd_codigos.randint(20, 180), 23 * 60 + 59) if d_uso == d else rnd_codigos.randint(12 * 60, 23 * 60)
            resultado.append((nuevo_codigo(), d_uso, m_uso, f"Ticket {next(_tickets):06d}"))
        else:
            resultado.append((nuevo_codigo(), None, None, None))
    return resultado


# ---------------------------------------------------------------- casos de atención
CASOS = [
    ("Problema", 2, "Puntos de mi visita no aparecen", "Visité la sala el fin de semana y no veo los puntos de esa visita en mi historial.",
     "Revisamos el registro de la visita: los puntos se abonaron correctamente y ya figuran en tu historial."),
    ("Problema", 2, "Saldo de puntos incorrecto", "Mi saldo bajó y no recuerdo haber usado ninguna promoción.",
     "El descuento corresponde al canje de una promoción realizado desde tu portal. Te enviamos el detalle del movimiento."),
    ("Solicitud", 3, "Información sobre promociones de mi nivel", "Quisiera saber qué beneficios tengo como socio y cómo usarlos.",
     "Te explicamos los beneficios de tu nivel. Puedes verlos y usarlos desde Mis promociones en el portal."),
    ("Queja", 1, "Demora en la atención en caja", "Esperé más de 20 minutos para que me atendieran en la caja principal.",
     "Lamentamos la demora. Reforzamos el personal de caja en horas punta y registramos tu comentario."),
    ("Solicitud", 4, "Copia de comprobante de consumo", "Necesito una copia de la boleta de mi consumo de la semana pasada.",
     "Te enviamos la copia del comprobante al correo registrado."),
    ("Problema", 5, "No puedo ingresar al portal", "El portal me dice que el correo o la contraseña son incorrectos.",
     "Verificamos tu cuenta y actualizamos tu correo de acceso. Ya puedes ingresar con normalidad."),
    ("Queja", 3, "Promoción agotada muy rápido", "Intenté usar la promoción el primer día y ya no tenía cupos.",
     "Los cupos de cada promoción son limitados. Trasladamos tu comentario a Marketing para próximas campañas."),
    ("Solicitud", 1, "Actualizar mi número de teléfono", "Cambié de número y quiero actualizarlo en mi perfil.",
     "Actualizamos tu número de teléfono en tu perfil de cliente."),
    ("Problema", 4, "Comprobante sin puntos", "Registré un consumo en el restaurante y no recibí puntos.",
     "El comprobante ya fue registrado y abonó los puntos correspondientes a tu consumo."),
    ("Queja", 1, "Ruido en la sala de juegos", "El volumen de la música en la sala de ruleta estaba muy alto.",
     "Ajustamos el volumen ambiental de la sala. Gracias por ayudarnos a mejorar."),
    ("Solicitud", 2, "Puntos por referir a un amigo", "Referí a un amigo y quisiera saber cuándo recibo mis puntos.",
     "Los 200 puntos se abonan cuando tu referido completa su primera visita. Ya fueron abonados a tu cuenta."),
    ("Problema", 3, "La promoción no aparece en mi portal", "Un amigo tiene una promoción que yo no veo en mi portal.",
     "Las promociones se asignan por nivel de socio. La que mencionas corresponde a otro nivel."),
]


def generar_casos(clientes: list[Cliente]) -> list[dict]:
    activos = [c for c in clientes if c.estado == "Activo"]
    casos = []
    for _ in range(96):
        c = rnd.choice(activos)
        d = rnd.randint(1, min(c.d_reg, DIAS) if c.d_reg > 1 else 1)
        tipo, cat, asunto, descripcion, respuesta = rnd.choice(CASOS)
        m = rnd.randint(9 * 60, 21 * 60)
        caso = {"dni": c.dni, "tipo": tipo, "cat": cat, "asunto": asunto, "descripcion": descripcion, "d": d, "m": m,
                "historial": [(None, None, "Pendiente", "Caso registrado", d, m)]}
        if d > 12 or rnd.random() < 0.35:
            d1 = max(d - rnd.randint(0, 1), 1)
            m1 = m + 90 if d1 == d else rnd.randint(9 * 60, 12 * 60)
            caso["historial"].append(("EMP002", "Pendiente", "En proceso", "Revisando el caso con el área responsable", d1, min(m1, 23 * 60)))
            if d > 4 and (d > 12 or rnd.random() < 0.5):
                d2 = max(d1 - rnd.randint(1, 4), 1)
                m2 = rnd.randint(10 * 60, 18 * 60)
                caso["historial"].append(("EMP002", "En proceso", "Resuelta", "Caso resuelto y comunicado al cliente", d2, m2))
                caso["respuesta"] = respuesta
                caso["cierre"] = (d2, m2)
        caso["estado"] = caso["historial"][-1][2]
        casos.append(caso)
    casos.sort(key=lambda x: clave(x["d"], x["m"]))
    for i, caso in enumerate(casos):
        caso["numero"] = f"AC-{1044 + i}"
    return casos


# ---------------------------------------------------------------- SQL
def fecha(d: int | str, m: int | str) -> str:
    """Fecha y hora relativas a hoy: `d` días atrás (número o columna) y `m` minutos del día."""
    dias = f"{-d}" if isinstance(d, int) else f"-{d}"
    return f"DATEADD(MINUTE, {m}, DATEADD(DAY, {dias}, @hoy))"


def insertar(lineas: list[str], tabla: str, columnas: str, filas: list[str]) -> None:
    for i in range(0, len(filas), 800):
        lineas.append(f"INSERT INTO {tabla} ({columnas}) VALUES\n" + ",\n".join(filas[i : i + 800]) + ";")


def generar_sql() -> str:
    clientes = generar_clientes()
    generar_actividad(clientes)
    ejecuciones = calcular_segmentos(clientes)
    promos = generar_promociones(clientes)
    casos = generar_casos(clientes)
    por_dni = {c.dni: c for c in clientes}

    L: list[str] = []
    L.append("-- =====================================================================")
    L.append("-- datos_un_anio.sql  (GENERADO por generar_datos_un_anio.py; no editar a mano)")
    L.append("-- Un año de operación simulada del portal, con fechas relativas a hoy.")
    L.append("-- Se carga con: .\\database\\desplegar_local.ps1 -Recrear -DatosAnio")
    L.append("-- =====================================================================")
    L.append("SET NOCOUNT ON;")
    L.append("SET XACT_ABORT ON;")
    L.append("IF EXISTS (SELECT 1 FROM PROMOCIONES WHERE codigo = 'CAMP01')")
    L.append("    THROW 50090, 'Los datos de un año ya están cargados. Recree la base con -Recrear -DatosAnio.', 1;")
    L.append("BEGIN TRAN;")
    L.append("DECLARE @hoy DATETIME = CAST(CAST(GETDATE() AS DATE) AS DATETIME);")

    # Tablas de trabajo
    L.append("CREATE TABLE #c (dni VARCHAR(15), nombres NVARCHAR(80), apellidos NVARCHAR(100), telefono VARCHAR(20), correo VARCHAR(100), d_reg INT, estado VARCHAR(20), dni_ref VARCHAR(15));")
    insertar(L, "#c", "dni, nombres, apellidos, telefono, correo, d_reg, estado, dni_ref",
             [f"('{c.dni}', {q(c.nombres)}, {q(c.apellidos)}, '{c.telefono}', '{c.correo}', {c.d_reg}, '{c.estado}', {q(c.dni_ref) if c.dni_ref else 'NULL'})" for c in clientes])
    L.append(f"""INSERT INTO USUARIOS (correo, password_hash, estado, ROLES_id_rol)
SELECT c.correo, CASE c.estado WHEN 'Activo' THEN '{HASH_DEMO}' ELSE '!sin-acceso' END, c.estado, r.id_rol
FROM #c c CROSS JOIN ROLES r WHERE r.nombre = 'Cliente';
INSERT INTO CLIENTES (dni, nombres, apellidos, telefono, fecha_registro, USUARIOS_id_usuario, fecha_consentimiento)
SELECT c.dni, c.nombres, c.apellidos, c.telefono, CAST(DATEADD(DAY, -c.d_reg, @hoy) AS DATE), u.id_usuario,
       -- Registrados por Servicio al Cliente: consentimiento al registrarse. Importados: lo aceptan al ingresar.
       CASE WHEN c.estado = 'Activo' THEN DATEADD(MINUTE, 600, DATEADD(DAY, -c.d_reg, @hoy)) END
FROM #c c INNER JOIN USUARIOS u ON u.correo = c.correo;
UPDATE cl SET CLIENTES_id_referente = r.id_cliente
FROM CLIENTES cl INNER JOIN #c c ON c.dni = cl.dni INNER JOIN CLIENTES r ON r.dni = c.dni_ref;
INSERT INTO MOVIMIENTOS_PUNTOS (tipo_movimiento, concepto, puntos, fecha, CLIENTES_id_cliente, VISITAS_id_visita)
SELECT 'Acumulacion', 'Bono de bienvenida', 100, {fecha('c.d_reg', 600)}, cl.id_cliente, NULL
FROM #c c INNER JOIN CLIENTES cl ON cl.dni = c.dni;""")

    # Visitas y sus puntos
    L.append("CREATE TABLE #v (dni VARCHAR(15), d INT, m INT, juego INT, empleado VARCHAR(20));")
    insertar(L, "#v", "dni, d, m, juego, empleado",
             [f"('{c.dni}', {d}, {m}, {JUEGOS[j]}, '{e}')" for c in clientes for (d, m, j, e) in c.visitas])
    L.append(f"""INSERT INTO VISITAS (fecha_visita, estado, CLIENTES_id_cliente, EMPLEADOS_id_empleado, JUEGOS_id_juego)
SELECT {fecha('v.d', 'v.m')}, 'Finalizada', cl.id_cliente, e.id_empleado, v.juego
FROM #v v INNER JOIN CLIENTES cl ON cl.dni = v.dni INNER JOIN EMPLEADOS e ON e.codigo_empleado = v.empleado;
INSERT INTO MOVIMIENTOS_PUNTOS (tipo_movimiento, concepto, puntos, fecha, CLIENTES_id_cliente, VISITAS_id_visita)
SELECT 'Acumulacion', 'Visita a sala', 50, vi.fecha_visita, vi.CLIENTES_id_cliente, vi.id_visita
FROM VISITAS vi INNER JOIN CLIENTES cl ON cl.id_cliente = vi.CLIENTES_id_cliente INNER JOIN #c c ON c.dni = cl.dni;
-- +200 al referente en la primera visita del referido
INSERT INTO MOVIMIENTOS_PUNTOS (tipo_movimiento, concepto, puntos, fecha, CLIENTES_id_cliente, VISITAS_id_visita)
SELECT 'Acumulacion', 'Cliente referido', 200, pv.fecha_visita, cl.CLIENTES_id_referente, pv.id_visita
FROM CLIENTES cl INNER JOIN #c c ON c.dni = cl.dni
CROSS APPLY (SELECT TOP 1 vi.id_visita, vi.fecha_visita FROM VISITAS vi WHERE vi.CLIENTES_id_cliente = cl.id_cliente
             ORDER BY vi.fecha_visita) pv
WHERE cl.CLIENTES_id_referente IS NOT NULL;""")

    # Comprobantes y puntos por consumo
    L.append("CREATE TABLE #k (dni VARCHAR(15), tipo VARCHAR(20), numero VARCHAR(30), d INT, m INT, total DECIMAL(12, 2));")
    insertar(L, "#k", "dni, tipo, numero, d, m, total",
             [f"('{c.dni}', '{t}', '{n}', {d}, {m}, {tot:.2f})" for c in clientes for (t, n, d, m, tot) in c.comprobantes])
    L.append(f"""INSERT INTO COMPROBANTES (tipo, numero, fecha_emision, total, CLIENTES_id_cliente)
SELECT k.tipo, k.numero, CAST(DATEADD(DAY, -k.d, @hoy) AS DATE), k.total, cl.id_cliente
FROM #k k INNER JOIN CLIENTES cl ON cl.dni = k.dni;
INSERT INTO DETALLE_COMPROBANTE (concepto, cantidad, precio_unitario, COMPROBANTES_id_comprobante)
SELECT 'Consumo en casino', 1, co.total, co.id_comprobante FROM COMPROBANTES co INNER JOIN #k k ON k.numero = co.numero AND k.tipo = co.tipo;
INSERT INTO MOVIMIENTOS_PUNTOS (tipo_movimiento, concepto, puntos, fecha, CLIENTES_id_cliente, VISITAS_id_visita, COMPROBANTES_id_comprobante)
SELECT 'Acumulacion', 'Consumo ' + k.numero, CAST(FLOOR(k.total / 10) AS INT), {fecha('k.d', 'k.m')}, co.CLIENTES_id_cliente, NULL, co.id_comprobante
FROM #k k INNER JOIN COMPROBANTES co ON co.numero = k.numero AND co.tipo = k.tipo
WHERE FLOOR(k.total / 10) > 0;""")

    # Historial de segmentos (el de hoy lo calcula usp_Segmentacion_Recalcular al final)
    filas_seg = []
    for c in clientes:
        tramos: list[list] = []
        for d in range(c.d_reg, 0, -1):
            seg = c.segmento_dia.get(d)
            if seg is None:
                continue
            if tramos and tramos[-1][0] == seg:
                tramos[-1][2] = d
            else:
                tramos.append([seg, d, d])
        for i, (seg, ini, fin) in enumerate(tramos):
            fin_sql = "NULL" if i == len(tramos) - 1 else f"CAST(DATEADD(DAY, -{fin}, @hoy) AS DATE)"
            filas_seg.append(f"('{c.dni}', '{seg}', {ini}, {fin_sql})")
    L.append("CREATE TABLE #s (dni VARCHAR(15), segmento VARCHAR(50), d_ini INT, fecha_fin DATE);")
    insertar(L, "#s", "dni, segmento, d_ini, fecha_fin", filas_seg)
    L.append("""INSERT INTO CLIENTE_SEGMENTO (fecha_inicio, fecha_fin, CLIENTES_id_cliente, SEGMENTOS_id_segmento)
SELECT CAST(DATEADD(DAY, -s.d_ini, @hoy) AS DATE), s.fecha_fin, cl.id_cliente, sg.id_segmento
FROM #s s INNER JOIN CLIENTES cl ON cl.dni = s.dni INNER JOIN SEGMENTOS sg ON sg.nombre = s.segmento;""")
    insertar(L, "SEGMENTACION_EJECUCIONES", "fecha, origen, USUARIOS_id_usuario, clientes_evaluados, cambios",
             [f"(DATEADD(HOUR, 6, DATEADD(DAY, -{d}, @hoy)), 'Automatico', NULL, {ev}, {ca})" for (d, ev, ca) in ejecuciones])

    # Promociones, segmentos, canjes y avisos
    L.append("DECLARE @autor INT = (SELECT id_empleado FROM EMPLEADOS WHERE codigo_empleado = 'EMP003');")
    L.append("DECLARE @admin INT = (SELECT TOP 1 u.id_usuario FROM USUARIOS u INNER JOIN ROLES r ON r.id_rol = u.ROLES_id_rol WHERE r.nombre = 'Administrador');")
    filas_p = []
    for p in promos:
        # Aprobada dos días antes del inicio, y nunca en el futuro
        aprob = "NULL" if p.estado == "Borrador" else fecha(max(p.d_ini + 2, 3), 11 * 60)
        aprobador = "NULL" if p.estado == "Borrador" else "@admin"
        filas_p.append(
            f"('{p.codigo}', {q(p.nombre)}, {p.descuento}, {q(p.descripcion)}, {p.puntos}, {p.cupos}, "
            f"CAST(DATEADD(DAY, {-p.d_ini}, @hoy) AS DATE), CAST(DATEADD(DAY, {-p.d_fin}, @hoy) AS DATE), '{p.estado}', "
            f"@autor, {aprobador}, {aprob}, {q(p.observacion)})"
        )
    insertar(L, "PROMOCIONES", "codigo, nombre, descuento, descripcion, puntos_requeridos, cupos, fecha_inicio, fecha_fin, estado, EMPLEADOS_id_autor, USUARIOS_id_aprobador, fecha_aprobacion, observacion_revision", filas_p)
    L.append("CREATE TABLE #ps (codigo VARCHAR(20), segmento VARCHAR(50));")
    insertar(L, "#ps", "codigo, segmento", [f"('{p.codigo}', '{s}')" for p in promos for s in p.segmentos])
    L.append("""INSERT INTO PROMOCION_SEGMENTO (PROMOCIONES_id_promocion, SEGMENTOS_id_segmento)
SELECT p.id_promocion, s.id_segmento FROM #ps x INNER JOIN PROMOCIONES p ON p.codigo = x.codigo INNER JOIN SEGMENTOS s ON s.nombre = x.segmento;""")
    L.append("CREATE TABLE #cj (dni VARCHAR(15), codigo VARCHAR(20), d INT, m INT, codigo_canje VARCHAR(12), d_uso INT, m_uso INT, referencia NVARCHAR(100));")
    insertar(L, "#cj", "dni, codigo, d, m, codigo_canje, d_uso, m_uso, referencia",
             [f"('{dn}', '{p.codigo}', {d}, {m}, '{cod}', {du if du is not None else 'NULL'}, {mu if mu is not None else 'NULL'}, {q(ref)})"
              for p in promos for (dn, d, m), (cod, du, mu, ref) in zip(p.canjes, usos_de_canjes(p), strict=True)])
    L.append(f"""INSERT INTO CANJES_PROMOCIONES (fecha_canje, estado, CLIENTES_id_cliente, PROMOCIONES_id_promocion, codigo, fecha_uso, referencia_uso)
SELECT {fecha('j.d', 'j.m')}, 'Completado', cl.id_cliente, p.id_promocion, j.codigo_canje,
       CASE WHEN j.d_uso IS NULL THEN NULL ELSE {fecha('j.d_uso', 'j.m_uso')} END, j.referencia
FROM #cj j INNER JOIN CLIENTES cl ON cl.dni = j.dni INNER JOIN PROMOCIONES p ON p.codigo = j.codigo;
INSERT INTO MOVIMIENTOS_PUNTOS (tipo_movimiento, concepto, puntos, fecha, CLIENTES_id_cliente, VISITAS_id_visita)
SELECT 'Canje', LEFT(N'Canje: ' + p.nombre, 150), -p.puntos_requeridos, {fecha('j.d', 'j.m')}, cl.id_cliente, NULL
FROM #cj j INNER JOIN CLIENTES cl ON cl.dni = j.dni INNER JOIN PROMOCIONES p ON p.codigo = j.codigo
WHERE p.puntos_requeridos > 0;""")

    filas_n = []
    for p in promos:
        if p.estado in ("Borrador", "Aprobada"):
            continue
        for c in clientes:
            if c.estado != "Activo" or c.segmento_dia.get(p.d_ini) not in p.segmentos:
                continue
            leida = p.d_ini > 10 or rnd.random() < 0.4
            filas_n.append(f"('{c.dni}', '{p.codigo}', {p.d_ini}, {8 * 60 + rnd.randint(0, 59)}, '{'Leida' if leida else 'No leida'}')")
    L.append("CREATE TABLE #n (dni VARCHAR(15), codigo VARCHAR(20), d INT, m INT, estado VARCHAR(20));")
    insertar(L, "#n", "dni, codigo, d, m, estado", filas_n)
    L.append(f"""INSERT INTO NOTIFICACIONES (mensaje, fecha, estado, USUARIOS_id_usuario, PROMOCIONES_id_promocion)
SELECT LEFT(N'Tienes una nueva promoción: ' + p.nombre, 500), {fecha('n.d', 'n.m')}, n.estado, cl.USUARIOS_id_usuario, p.id_promocion
FROM #n n INNER JOIN CLIENTES cl ON cl.dni = n.dni INNER JOIN PROMOCIONES p ON p.codigo = n.codigo;""")

    # Casos de atención con su historial
    filas_i, filas_h = [], []
    for caso in casos:
        resuelto = caso["estado"] == "Resuelta"
        cierre = fecha(*caso["cierre"]) if resuelto else "NULL"
        empleado = "NULL" if caso["estado"] == "Pendiente" else "'EMP002'"
        filas_i.append(
            f"('{caso['numero']}', '{caso['dni']}', '{caso['tipo']}', {caso['cat']}, {q(caso['asunto'])}, {q(caso['descripcion'])}, "
            f"'{caso['estado']}', {q(caso.get('respuesta'))}, {caso['d']}, {caso['m']}, {cierre if resuelto else 'NULL'}, {empleado})"
        )
        for emp, ant, nuevo, com, d, m in caso["historial"]:
            filas_h.append(f"('{caso['numero']}', {q(emp) if emp else 'NULL'}, {q(ant) if ant else 'NULL'}, '{nuevo}', {q(com)}, {d}, {m})")
    L.append("CREATE TABLE #i (numero VARCHAR(20), dni VARCHAR(15), tipo VARCHAR(20), cat INT, asunto NVARCHAR(150), descripcion NVARCHAR(500), estado VARCHAR(20), respuesta NVARCHAR(500), d INT, m INT, cierre DATETIME, empleado VARCHAR(20));")
    insertar(L, "#i", "numero, dni, tipo, cat, asunto, descripcion, estado, respuesta, d, m, cierre, empleado", filas_i)
    L.append(f"""INSERT INTO INCIDENCIAS (numero_caso, tipo, asunto, descripcion, estado, respuesta_solucion, fecha_registro, fecha_cierre,
                         CATEGORIAS_INCIDENCIAS_id_categoria, CLIENTES_id_cliente, EMPLEADOS_id_empleado)
SELECT i.numero, i.tipo, i.asunto, i.descripcion, i.estado, i.respuesta, {fecha('i.d', 'i.m')}, i.cierre, i.cat, cl.id_cliente, e.id_empleado
FROM #i i INNER JOIN CLIENTES cl ON cl.dni = i.dni LEFT JOIN EMPLEADOS e ON e.codigo_empleado = i.empleado;""")
    L.append("CREATE TABLE #h (numero VARCHAR(20), empleado VARCHAR(20), anterior VARCHAR(20), nuevo VARCHAR(20), comentario NVARCHAR(500), d INT, m INT);")
    insertar(L, "#h", "numero, empleado, anterior, nuevo, comentario, d, m", filas_h)
    L.append(f"""INSERT INTO HISTORIAL_INCIDENCIAS (INCIDENCIAS_id_incidencia, EMPLEADOS_id_empleado, estado_anterior, estado_nuevo, comentario, fecha_cambio)
SELECT i.id_incidencia, e.id_empleado, h.anterior, h.nuevo, h.comentario, {fecha('h.d', 'h.m')}
FROM #h h INNER JOIN INCIDENCIAS i ON i.numero_caso = h.numero LEFT JOIN EMPLEADOS e ON e.codigo_empleado = h.empleado;""")

    L.append("COMMIT;")
    L.append("GO")
    # Cierre: secuencia de casos, segmentación de hoy y estados de promociones
    L.append("""DECLARE @siguiente BIGINT = 1 + ISNULL((SELECT MAX(TRY_CAST(SUBSTRING(numero_caso, 4, 20) AS BIGINT))
                                         FROM INCIDENCIAS WHERE numero_caso LIKE 'AC-%'), 0);
DECLARE @sql NVARCHAR(300) = N'ALTER SEQUENCE dbo.SEQ_NUMERO_CASO RESTART WITH ' + CAST(@siguiente AS NVARCHAR(20)) + N';';
EXEC sp_executesql @sql;
GO
CREATE TABLE #rec (id_ejecucion INT, clientes_evaluados INT, cambios INT);
INSERT #rec EXEC dbo.usp_Segmentacion_Recalcular 'Automatico', NULL;
DECLARE @ignorar TABLE (activadas INT, finalizadas INT, agotadas INT, avisos INT);
INSERT @ignorar EXEC dbo.usp_Promociones_ActualizarEstados;
GO""")
    # Correcciones y promociones (H3, H4, H5, H7): alcance, tope y juego de las campañas, un comprobante
    # anulado, un ajuste manual de puntos y una campaña suspendida, hechos con los procedimientos reales.
    L.append("""UPDATE p SET aplica_a = x.aplica_a, tope_descuento = x.tope, JUEGOS_id_juego = j.id_juego
FROM PROMOCIONES p
INNER JOIN (VALUES ('CAMP01', 'Bar', NULL, NULL), ('CAMP02', 'Juego', 100, 'Blackjack'),
                   ('CAMP03', 'Restaurante', 150, NULL), ('CAMP04', 'Juego', NULL, 'Ruleta'),
                   ('CAMP06', 'Entradas y eventos', NULL, 'Poker'), ('CAMP07', 'Entradas y eventos', NULL, NULL),
                   ('CAMP08', 'Estacionamiento', 20, NULL), ('CAMP09', 'Bar', NULL, NULL),
                   ('CAMP11', 'Bar', 60, NULL), ('CAMP12', 'Entradas y eventos', 200, NULL),
                   ('CAMP13', 'Juego', NULL, 'Poker')) x (codigo, aplica_a, tope, juego) ON x.codigo = p.codigo
LEFT JOIN JUEGOS j ON j.nombre = x.juego;
GO
DECLARE @sc INT = (SELECT u.id_usuario FROM EMPLEADOS e INNER JOIN USUARIOS u ON u.id_usuario = e.USUARIOS_id_usuario
                   WHERE e.codigo_empleado = 'EMP002');
DECLARE @admin INT = (SELECT TOP 1 u.id_usuario FROM USUARIOS u INNER JOIN ROLES r ON r.id_rol = u.ROLES_id_rol
                      WHERE r.nombre = 'Administrador' ORDER BY u.id_usuario);
DECLARE @mk INT = (SELECT u.id_usuario FROM EMPLEADOS e INNER JOIN USUARIOS u ON u.id_usuario = e.USUARIOS_id_usuario
                   WHERE e.codigo_empleado = 'EMP003');
-- Comprobante digitado con un monto equivocado: el mas reciente cuyo cliente aun tiene los puntos
DECLARE @k INT, @cli INT, @num VARCHAR(30);
SELECT TOP 1 @k = k.id_comprobante, @cli = k.CLIENTES_id_cliente, @num = k.numero
FROM COMPROBANTES k INNER JOIN MOVIMIENTOS_PUNTOS m ON m.COMPROBANTES_id_comprobante = k.id_comprobante
WHERE m.puntos > 0 AND m.puntos <= (SELECT SUM(puntos) FROM MOVIMIENTOS_PUNTOS t WHERE t.CLIENTES_id_cliente = k.CLIENTES_id_cliente)
ORDER BY k.fecha_emision DESC, k.id_comprobante DESC;
DECLARE @r1 TABLE (id_comprobante INT, numero VARCHAR(30), puntos_descontados INT, saldo INT);
INSERT @r1 EXEC dbo.usp_Comprobantes_Anular @cli, @k, N'Monto mal digitado: se registró el comprobante correcto', @sc;
EXEC dbo.usp_Auditoria_Registrar @sc, N'Lucia Castillo Vega (Servicio al Cliente)', N'Anulación de comprobante', N'Cliente', @cli,
     N'Comprobante anulado. Motivo: Monto mal digitado';
-- Visita que no se registró a tiempo: el Administrador suma los puntos
DECLARE @carlos INT = (SELECT id_cliente FROM CLIENTES WHERE dni = '74125896');
DECLARE @r2 TABLE (saldo INT);
INSERT @r2 EXEC dbo.usp_Puntos_Ajustar @carlos, 10, N'Visita del 10/11 no registrada en sala';
EXEC dbo.usp_Auditoria_Registrar @admin, N'Administrador', N'Ajuste de puntos', N'Cliente', @carlos,
     N'+10 puntos. Motivo: Visita del 10/11 no registrada en sala';
-- La gala navideña se suspende hasta confirmar la fecha del evento
DECLARE @gala INT = (SELECT id_promocion FROM PROMOCIONES WHERE codigo = 'CAMP12');
DECLARE @r3 TABLE (id_promocion INT, estado VARCHAR(20), avisos INT);
IF (SELECT estado FROM PROMOCIONES WHERE id_promocion = @gala) IN ('Aprobada', 'Activa')
BEGIN
    INSERT @r3 EXEC dbo.usp_Promociones_Suspender @gala, N'Fecha del evento por confirmar con el proveedor', @mk;
    EXEC dbo.usp_Auditoria_Registrar @mk, N'Diego Ramos (Marketing)', N'Suspensión de promoción', N'Promoción', @gala,
         N'Fecha del evento por confirmar con el proveedor';
END
GO""")
    # Atención (H8, H9): conversación en un caso abierto, con el aviso al cliente que crea el procedimiento
    L.append("""DECLARE @caso INT, @cli INT;
SELECT TOP 1 @caso = id_incidencia, @cli = CLIENTES_id_cliente FROM INCIDENCIAS WHERE estado = 'En proceso'
ORDER BY fecha_registro DESC;
IF @caso IS NOT NULL
BEGIN
    DECLARE @emp INT = (SELECT id_empleado FROM EMPLEADOS WHERE codigo_empleado = 'EMP002');
    EXEC dbo.usp_Incidencias_Comentar @caso, N'Adjunto el número de ticket de la mesa: 000123.', @cli, NULL;
    EXEC dbo.usp_Incidencias_Comentar @caso, N'Gracias, con ese ticket ubicamos tu visita. Te confirmamos hoy.', NULL, @emp;
END
GO""")
    L.append("""SELECT 'Clientes' AS dato, COUNT(*) AS total FROM CLIENTES UNION ALL
SELECT 'Visitas', COUNT(*) FROM VISITAS UNION ALL
SELECT 'Comprobantes', COUNT(*) FROM COMPROBANTES UNION ALL
SELECT 'Movimientos de puntos', COUNT(*) FROM MOVIMIENTOS_PUNTOS UNION ALL
SELECT 'Promociones', COUNT(*) FROM PROMOCIONES UNION ALL
SELECT 'Canjes', COUNT(*) FROM CANJES_PROMOCIONES UNION ALL
SELECT 'Avisos', COUNT(*) FROM NOTIFICACIONES UNION ALL
SELECT 'Casos', COUNT(*) FROM INCIDENCIAS;
GO""")
    return "\n".join(L) + "\n"


if __name__ == "__main__":
    SALIDA.write_text(generar_sql(), encoding="utf-8", newline="\n")
    print(f"Generado {SALIDA}")
