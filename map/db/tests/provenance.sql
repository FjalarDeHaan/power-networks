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
INSERT INTO run (id, agent, started, protocol, harness, output)
OVERRIDING SYSTEM VALUE VALUES
    (-1, -1, now(), 'draft', NULL, NULL),
    (-2, -2, now(), 'draft', 'Some harness', '{"raw": "output"}');

INSERT INTO fragment (id, source, locator, span, text, run)
OVERRIDING SYSTEM VALUE VALUES
    (-1, -1, 's 1(1)', NULL,     'The Minister may paint the shed.',  -2),
    (-2, -2, 's 1(1)', NULL,     'The Minister must paint the shed.', -1),
    (-3, -3, 'p 1',    '[0,20)', 'The shed is painted.',              -2);

-- The public view hides statute text, keeps open text, and always gives a hash.
DO $$
BEGIN
    ASSERT (SELECT text IS NULL     FROM fragment_public WHERE id = -1), 'statute text leaked';
    ASSERT (SELECT text IS NOT NULL FROM fragment_public WHERE id = -3), 'open text missing';
    ASSERT (SELECT count(*) = 3 AND count(hash) = 3 FROM fragment_public), 'row or hash missing';
    ASSERT (SELECT count(DISTINCT hash) = 3 FROM fragment_public), 'amended text has the same hash';
    RAISE NOTICE 'ok: public view';
END $$;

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
    $q$INSERT INTO fragment (source, locator, text) VALUES (-1, 's 2', 'x')$q$, '23502');
SELECT pg_temp.refuses('the same passage cut twice',
    $q$INSERT INTO fragment (source, locator, text, run) VALUES (-1, 's 1(1)', 'x', -1)$q$, '23505');
SELECT pg_temp.refuses('a reader that is neither human nor model',
    $q$INSERT INTO agent (type, name) VALUES ('committee', 'x')$q$, '23514');

ROLLBACK;
