"""Plataforma de trazabilidad de AOM-Technologies (lab).

Que lote se produjo, en que camara estuvo, a que temperatura y a donde se
envio. Los trabajadores entran con su cuenta del dominio (LDAPS contra los DC)
y los permisos salen de sus grupos de Active Directory:
  - todos los grupos de departamento (G_*) pueden consultar;
  - los de ROLES_ESCRITURA (por defecto G_Operaciones) ademas registran
    lecturas de temperatura y envios.
Los clientes, sin cuenta, solo pueden consultar su lote con el codigo de
seguimiento que se les da (/consulta). Es lo unico que publica WEB01 en internet.

Configuracion por variables de entorno (/etc/trazabilidad/app.env).
"""
import json
import logging
import os
import re
import secrets
import ssl
import uuid
from datetime import timedelta
from functools import wraps

import psycopg2
import psycopg2.extras
from flask import (Flask, abort, flash, g, redirect, render_template, request,
                   session, url_for)
from ldap3 import NONE, SIMPLE, Connection, Server, ServerPool, Tls
from ldap3.core.exceptions import LDAPException
from ldap3.utils.conv import escape_filter_chars
from werkzeug.middleware.proxy_fix import ProxyFix

app = Flask(__name__)
# Delante esta Nginx (en la misma maquina): la IP real del usuario llega en
# X-Forwarded-For y el esquema (https) en X-Forwarded-Proto
app.wsgi_app = ProxyFix(app.wsgi_app, x_for=1, x_proto=1)
app.config.update(
    SECRET_KEY=open(os.environ["SECRET_KEY_FILE"]).read().strip(),
    SESSION_COOKIE_SECURE=True,
    SESSION_COOKIE_HTTPONLY=True,
    SESSION_COOKIE_SAMESITE="Lax",
    PERMANENT_SESSION_LIFETIME=timedelta(hours=8),
)

DOMINIO = os.environ["LDAP_DOMINIO"]                  # aomtech.lab
BASE_DN = os.environ["LDAP_BASE_DN"]                  # DC=aomtech,DC=lab
LDAP_SERVIDORES = os.environ["LDAP_SERVIDORES"].split(",")
CA = os.environ["CA_FICHERO"]
GRUPO_PREFIJO = os.environ.get("ROLES_LECTURA_PREFIJO", "G_")
ROLES_ESCRITURA = set(os.environ.get("ROLES_ESCRITURA", "G_Operaciones").split(","))
USUARIO_VALIDO = re.compile(r"^[a-z0-9][a-z0-9._-]{0,63}$")

# Registro de eventos de seguridad en JSON, una linea por evento (lo lee Wazuh)
eventos = logging.getLogger("eventos")
eventos.setLevel(logging.INFO)
_h = logging.FileHandler(os.environ.get("REGISTRO", "/var/log/trazabilidad/eventos.json"))
_h.setFormatter(logging.Formatter("%(message)s"))
eventos.addHandler(_h)


def evento(tipo, **datos):
    datos.update(aplicacion="trazabilidad", evento=tipo, ip=request.remote_addr,
                 usuario=datos.get("usuario") or session.get("usuario"))
    eventos.info(json.dumps(datos, ensure_ascii=False))


# --- Base de datos (DB01, siempre por TLS con verificacion del certificado) ---
def bd():
    if "bd" not in g:
        g.bd = psycopg2.connect(
            host=os.environ["DB_HOST"], dbname=os.environ["DB_NOMBRE"],
            user=os.environ["DB_USUARIO"], password=os.environ["DB_CLAVE"],
            sslmode="verify-full", sslrootcert=CA, connect_timeout=5,
            cursor_factory=psycopg2.extras.RealDictCursor)
    return g.bd


@app.teardown_appcontext
def cerrar_bd(_):
    conexion = g.pop("bd", None)
    if conexion is not None:
        conexion.close()


def consulta(sql, parametros=(), una=False):
    with bd().cursor() as cur:
        cur.execute(sql, parametros)
        return cur.fetchone() if una else cur.fetchall()


# --- Inicio de sesion contra Active Directory por LDAPS ---
def autenticar(usuario, clave):
    """Devuelve los grupos del usuario si la contrasena es correcta; si no, None."""
    # Una contrasena vacia haria un "bind anonimo" que LDAP da por bueno
    if not clave or not USUARIO_VALIDO.match(usuario):
        return None
    # Contexto TLS por defecto de Python, con la CA del lab; ldap3 comprueba ademas
    # que el certificado lleva el nombre del DC
    tls = Tls(ca_certs_file=CA, validate=ssl.CERT_REQUIRED)
    pool = ServerPool([Server(s, port=636, use_ssl=True, tls=tls, get_info=NONE, connect_timeout=5)
                       for s in LDAP_SERVIDORES], active=True, exhaust=True)
    try:
        con = Connection(pool, user=f"{usuario}@{DOMINIO}", password=clave,
                         authentication=SIMPLE, read_only=True)
        if not con.bind():
            return None
        con.search(BASE_DN, f"(sAMAccountName={escape_filter_chars(usuario)})",
                   attributes=["memberOf", "displayName"])
        if not con.entries:
            return None
        entrada = con.entries[0]
        grupos = [dn.split(",", 1)[0][3:] for dn in entrada.memberOf.values]
        con.unbind()
        return {"grupos": grupos, "nombre": str(entrada.displayName or usuario)}
    except LDAPException as e:
        app.logger.error("LDAP: %s", e)
        return None


def requiere_sesion(escritura=False):
    def decorador(f):
        @wraps(f)
        def envoltura(*a, **k):
            if "usuario" not in session:
                return redirect(url_for("entrar", siguiente=request.path))
            if escritura and not session.get("escritura"):
                evento("acceso_denegado", ruta=request.path)
                abort(403)
            return f(*a, **k)
        return envoltura
    return decorador


# Proteccion CSRF sencilla: un token por sesion en cada formulario
@app.before_request
def csrf():
    if request.method == "POST":
        token = session.get("csrf")
        if not token or not secrets.compare_digest(token, request.form.get("csrf", "")):
            abort(400)


@app.context_processor
def plantillas():
    # La consulta publica no usa formularios POST ni sesion: no se crea cookie
    if request.endpoint == "consulta_publica":
        return {"csrf": ""}
    if "csrf" not in session:
        session["csrf"] = secrets.token_urlsafe(32)
    return {"csrf": session["csrf"]}


@app.after_request
def cabeceras(resp):
    resp.headers["X-Content-Type-Options"] = "nosniff"
    resp.headers["X-Frame-Options"] = "DENY"
    resp.headers["Content-Security-Policy"] = "default-src 'self'; style-src 'self'"
    resp.headers["Referrer-Policy"] = "same-origin"
    return resp


# --- Rutas ---
@app.route("/entrar", methods=["GET", "POST"])
def entrar():
    if request.method == "POST":
        usuario = request.form.get("usuario", "").strip().lower()
        datos = autenticar(usuario, request.form.get("clave", ""))
        if not datos:
            evento("login_fallido", usuario=usuario)
            flash("Usuario o contrasena incorrectos.")
            return render_template("entrar.html"), 401
        lectura = [x for x in datos["grupos"] if x.startswith(GRUPO_PREFIJO)]
        if not lectura:
            evento("login_sin_permiso", usuario=usuario)
            flash("Tu cuenta no tiene acceso a la plataforma.")
            return render_template("entrar.html"), 403
        session.clear()
        session.permanent = True
        session.update(usuario=usuario, nombre=datos["nombre"], grupos=lectura,
                       escritura=bool(ROLES_ESCRITURA & set(datos["grupos"])),
                       csrf=secrets.token_urlsafe(32))
        evento("login_correcto", grupos=lectura, escritura=session["escritura"])
        siguiente = request.args.get("siguiente", "/")
        return redirect(siguiente if siguiente.startswith("/") and not siguiente.startswith("//") else "/")
    return render_template("entrar.html")


@app.route("/salir", methods=["POST"])
def salir():
    evento("logout")
    session.clear()
    return redirect(url_for("entrar"))


@app.route("/")
@requiere_sesion()
def lotes():
    q = request.args.get("q", "").strip()
    filas = consulta("""
        SELECT l.codigo, l.producto, c.nombre AS cliente, l.fecha_produccion,
               EXISTS (SELECT 1 FROM envios e WHERE e.lote_id = l.id) AS enviado
        FROM lotes l JOIN clientes c ON c.id = l.cliente_id
        WHERE %(q)s = '' OR l.codigo ILIKE %(p)s OR l.producto ILIKE %(p)s OR c.nombre ILIKE %(p)s
        ORDER BY l.fecha_produccion DESC, l.codigo""", {"q": q, "p": f"%{q}%"})
    return render_template("lotes.html", lotes=filas, q=q)


@app.route("/lote/<codigo>")
@requiere_sesion()
def lote(codigo):
    datos = consulta("""
        SELECT l.id, l.codigo, l.codigo_cliente, l.producto, l.fecha_produccion, c.nombre AS cliente, c.localidad
        FROM lotes l JOIN clientes c ON c.id = l.cliente_id WHERE l.codigo = %s""", (codigo,), una=True)
    if not datos:
        abort(404)
    estancias = consulta("""
        SELECT ca.nombre AS camara, ca.temp_min, ca.temp_max, e.entrada, e.salida,
               min(r.temperatura) AS minima, max(r.temperatura) AS maxima,
               count(*) FILTER (WHERE r.temperatura < ca.temp_min OR r.temperatura > ca.temp_max) AS fuera
        FROM estancias e
        JOIN camaras ca ON ca.id = e.camara_id
        LEFT JOIN lecturas r ON r.camara_id = ca.id AND r.momento BETWEEN e.entrada AND coalesce(e.salida, now())
        WHERE e.lote_id = %s
        GROUP BY ca.nombre, ca.temp_min, ca.temp_max, e.entrada, e.salida
        ORDER BY e.entrada""", (datos["id"],))
    envios = consulta("""SELECT destino, transportista, fecha, registrado_por FROM envios
                         WHERE lote_id = %s ORDER BY fecha""", (datos["id"],))
    evento("consulta_lote", lote=codigo)
    return render_template("lote.html", lote=datos, estancias=estancias, envios=envios)


@app.route("/camaras")
@requiere_sesion()
def camaras():
    filas = consulta("""
        SELECT ca.id, ca.nombre, ca.temp_min, ca.temp_max, u.temperatura, u.momento, u.registrado_por
        FROM camaras ca
        LEFT JOIN LATERAL (SELECT temperatura, momento, registrado_por FROM lecturas
                           WHERE camara_id = ca.id ORDER BY momento DESC LIMIT 1) u ON true
        ORDER BY ca.id""")
    return render_template("camaras.html", camaras=filas)


@app.route("/registrar/lectura", methods=["POST"])
@requiere_sesion(escritura=True)
def registrar_lectura():
    try:
        camara = int(request.form["camara"])
        temperatura = round(float(request.form["temperatura"].replace(",", ".")), 1)
        if not -40 <= temperatura <= 60:
            raise ValueError
    except (KeyError, ValueError):
        flash("Datos de la lectura no validos.")
        return redirect(url_for("camaras"))
    with bd(), bd().cursor() as cur:
        cur.execute("""INSERT INTO lecturas (camara_id, momento, temperatura, registrado_por)
                       VALUES (%s, now(), %s, %s)""", (camara, temperatura, session["usuario"]))
    evento("registro_lectura", camara=camara, temperatura=temperatura)
    flash("Lectura registrada.")
    return redirect(url_for("camaras"))


@app.route("/registrar/envio", methods=["POST"])
@requiere_sesion(escritura=True)
def registrar_envio():
    codigo = request.form.get("lote", "").strip()
    destino = request.form.get("destino", "").strip()[:200]
    transportista = request.form.get("transportista", "").strip()[:200]
    if not (destino and transportista):
        flash("Faltan el destino o el transportista.")
        return redirect(url_for("lote", codigo=codigo))
    datos = consulta("SELECT id FROM lotes WHERE codigo = %s", (codigo,), una=True)
    if not datos:
        abort(404)
    # El envio y la salida de la camara van juntos (una sola transaccion)
    with bd(), bd().cursor() as cur:
        cur.execute("""INSERT INTO envios (lote_id, destino, transportista, fecha, registrado_por)
                       VALUES (%s, %s, %s, now(), %s)""", (datos["id"], destino, transportista, session["usuario"]))
        cur.execute("UPDATE estancias SET salida = now() WHERE lote_id = %s AND salida IS NULL", (datos["id"],))
    evento("registro_envio", lote=codigo, destino=destino)
    flash("Envio registrado.")
    return redirect(url_for("lote", codigo=codigo))


# --- Consulta publica para los clientes (la publica WEB01) ---
# Solo lectura, sin sesion y con el codigo de seguimiento aleatorio del lote.
# No muestra quien registro cada dato ni el resto de lotes.
@app.route("/consulta")
def consulta_publica():
    codigo = request.args.get("codigo", "").strip()
    if not codigo:
        return render_template("consulta.html", lote=None, codigo="")
    try:
        codigo = str(uuid.UUID(codigo))
    except ValueError:
        evento("consulta_publica", encontrado=False)
        return render_template("consulta.html", lote=None, codigo=codigo, error=True), 404
    datos = consulta("""
        SELECT l.id, l.codigo, l.producto, l.fecha_produccion
        FROM lotes l WHERE l.codigo_cliente = %s""", (codigo,), una=True)
    if not datos:
        evento("consulta_publica", encontrado=False)
        return render_template("consulta.html", lote=None, codigo=codigo, error=True), 404
    estancias = consulta("""
        SELECT ca.temp_min, ca.temp_max, e.entrada, e.salida,
               min(r.temperatura) AS minima, max(r.temperatura) AS maxima,
               count(*) FILTER (WHERE r.temperatura < ca.temp_min OR r.temperatura > ca.temp_max) AS fuera
        FROM estancias e
        JOIN camaras ca ON ca.id = e.camara_id
        LEFT JOIN lecturas r ON r.camara_id = ca.id AND r.momento BETWEEN e.entrada AND coalesce(e.salida, now())
        WHERE e.lote_id = %s
        GROUP BY ca.temp_min, ca.temp_max, e.entrada, e.salida
        ORDER BY e.entrada""", (datos["id"],))
    envios = consulta("""SELECT destino, transportista, fecha FROM envios
                         WHERE lote_id = %s ORDER BY fecha""", (datos["id"],))
    evento("consulta_publica", encontrado=True, lote=datos["codigo"])
    return render_template("consulta.html", lote=datos, estancias=estancias, envios=envios, codigo=codigo)


@app.errorhandler(403)
def prohibido(_):
    return render_template("error.html", mensaje="No tienes permiso para hacer esto."), 403


@app.errorhandler(404)
def no_encontrado(_):
    return render_template("error.html", mensaje="No existe."), 404
