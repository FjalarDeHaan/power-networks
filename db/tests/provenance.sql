-- Tests for provenance.sql. Everything is rolled back.
-- psql -v ON_ERROR_STOP=1 -f tests/provenance.sql
-- All documents and passages here are invented.
-- Fixture ids are negative so they can never clash with real rows.
BEGIN;

INSERT INTO entity (id, kind, name) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'instrument', 'Example Act'), (-2, 'organisation', 'Example Health');
INSERT INTO instrument   (id) VALUES (-1);
INSERT INTO organisation (id) VALUES (-2);

INSERT INTO source (id, title, version, instrument, retrieved, hash, licence)
OVERRIDING SYSTEM VALUE VALUES
    (-1, 'Example Act',   'Version 1', -1,   now(), repeat('a', 64), 'Victorian legislation'),
    (-2, 'Example Act',   'Version 2', -1,   now(), repeat('b', 64), 'Victorian legislation'),
    (-3, 'Media release', NULL,        NULL, now(), repeat('c', 64), 'CC BY 4.0');

INSERT INTO agent (id, type, name) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'human', 'Reader One'), (-2, 'model', 'model-x');
INSERT INTO run (id, agent, started, protocol, harness)
OVERRIDING SYSTEM VALUE VALUES
    (-1, -1, now(), 'draft', NULL),
    (-2, -2, now(), 'draft', 'Some harness');

-- The public part stands on its own, before any private text is loaded.
INSERT INTO fragment (id, source, locator, span, hash, run)
OVERRIDING SYSTEM VALUE VALUES
    (-1, -1, 's 1(1)', NULL,     encode(sha256('The Minister may paint the shed.'),  'hex'), -2),
    (-2, -2, 's 1(1)', NULL,     encode(sha256('The Minister must paint the shed.'), 'hex'), -1),
    (-3, -3, 'p 1',    '[0,20)', encode(sha256('The shed is painted.'),              'hex'), -2);
DO $$ BEGIN RAISE NOTICE 'ok: accepted, fragments without their text'; END $$;

-- The private part: text that matches its fragment, and a model's raw output.
INSERT INTO snippet (fragment, hash, text)
SELECT id, hash, 'The Minister may paint the shed.' FROM fragment WHERE id = -1;
INSERT INTO output (run, content) VALUES (-2, '{"raw": "output"}');
DO $$ BEGIN RAISE NOTICE 'ok: accepted, matching text and raw output'; END $$;

CREATE FUNCTION pg_temp.refuses(label text, statement text, expected text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
    BEGIN
        EXECUTE statement;
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = expected THEN
            RAISE NOTICE 'ok: refused, %', label;
            RETURN;
        END IF;
        RAISE;
    END;
    RAISE EXCEPTION 'NOT refused: %', label;
END $$;

-- 23502 not null, 23503 foreign key, 23505 unique, 23514 check
SELECT pg_temp.refuses('a source that claims to be the text of an organisation',
    $q$INSERT INTO source (title, instrument, retrieved, hash) VALUES ('x', -2, now(), repeat('d', 64))$q$, '23503');
SELECT pg_temp.refuses('the same file loaded twice',
    $q$INSERT INTO source (title, retrieved, hash) VALUES ('x', now(), repeat('a', 64))$q$, '23505');
SELECT pg_temp.refuses('a licence we have not described',
    $q$INSERT INTO source (title, retrieved, hash, licence) VALUES ('x', now(), repeat('d', 64), 'probably fine')$q$, '23503');
SELECT pg_temp.refuses('a fragment nobody read',
    $q$INSERT INTO fragment (source, locator, hash) VALUES (-1, 's 2', repeat('d', 64))$q$, '23502');
SELECT pg_temp.refuses('the same passage cut twice',
    $q$INSERT INTO fragment (source, locator, hash, run) VALUES (-1, 's 1(1)', repeat('d', 64), -1)$q$, '23505');
SELECT pg_temp.refuses('text that does not match its own hash',
    $q$INSERT INTO snippet (fragment, hash, text)
       SELECT id, hash, 'The Minister may paint the shed.' FROM fragment WHERE id = -2$q$, '23514');
SELECT pg_temp.refuses('text that belongs to another fragment',
    $q$INSERT INTO snippet (fragment, hash, text)
       SELECT -2, hash, 'The Minister may paint the shed.' FROM fragment WHERE id = -1$q$, '23503');
SELECT pg_temp.refuses('a reader that is neither human nor model',
    $q$INSERT INTO agent (type, name) VALUES ('committee', 'x')$q$, '23514');

ROLLBACK;
