-- Base de datos "trazabilidad" de AOM-Technologies (lab).
-- Que lote se produjo, en que camara estuvo, a que temperatura y a donde se
-- envio. Lo ejecuta Ansible una sola vez, con el rol propietario.

CREATE TABLE IF NOT EXISTS clientes (
    id          serial PRIMARY KEY,
    nombre      text NOT NULL UNIQUE,
    localidad   text NOT NULL
);

CREATE TABLE IF NOT EXISTS camaras (
    id          serial PRIMARY KEY,
    nombre      text NOT NULL UNIQUE,
    temp_min    numeric(4,1) NOT NULL,   -- grados C
    temp_max    numeric(4,1) NOT NULL,
    CHECK (temp_min < temp_max)
);

CREATE TABLE IF NOT EXISTS lotes (
    id               serial PRIMARY KEY,
    codigo           text NOT NULL UNIQUE,
    producto         text NOT NULL,
    cliente_id       integer NOT NULL REFERENCES clientes(id),
    fecha_produccion date NOT NULL
);

-- Que lote estuvo en que camara y cuando (salida vacia = sigue dentro)
CREATE TABLE IF NOT EXISTS estancias (
    id          serial PRIMARY KEY,
    lote_id     integer NOT NULL REFERENCES lotes(id),
    camara_id   integer NOT NULL REFERENCES camaras(id),
    entrada     timestamptz NOT NULL,
    salida      timestamptz,
    CHECK (salida IS NULL OR salida > entrada)
);

-- Temperatura de una camara en un momento dado
CREATE TABLE IF NOT EXISTS lecturas (
    id              bigserial PRIMARY KEY,
    camara_id       integer NOT NULL REFERENCES camaras(id),
    momento         timestamptz NOT NULL,
    temperatura     numeric(4,1) NOT NULL,
    registrado_por  text NOT NULL DEFAULT current_user
);
CREATE INDEX IF NOT EXISTS lecturas_camara_momento ON lecturas (camara_id, momento);

CREATE TABLE IF NOT EXISTS envios (
    id              serial PRIMARY KEY,
    lote_id         integer NOT NULL REFERENCES lotes(id),
    destino         text NOT NULL,
    transportista   text NOT NULL,
    fecha           timestamptz NOT NULL,
    registrado_por  text NOT NULL DEFAULT current_user
);
