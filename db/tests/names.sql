-- Tests for names.sql. Everything is rolled back.
-- psql -v ON_ERROR_STOP=1 -f tests/names.sql
-- Fixture ids are negative so they can never clash with real rows.
BEGIN;

INSERT INTO entity (id, kind, name) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'organisation', 'Example Dental'),
    (-2, 'instrument', 'Example order');
INSERT INTO organisation (id) VALUES (-1);
INSERT INTO instrument (id) VALUES (-2);
INSERT INTO agent (id, type, name) OVERRIDING SYSTEM VALUE VALUES (-1, 'human', 'Reader One');
INSERT INTO run (id, agent, started, protocol) OVERRIDING SYSTEM VALUE VALUES (-1, -1, now(), 'draft');
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'named',  '(,2025-07-01)', 'assumed', -1, 'It was called Example Dental.'),
    (-2, 'named',  '[2025-07-01,)', 'assumed', -1, 'It is called Example Oral.'),
    (-3, 'exists', '(,)',           'assumed', -1, 'Not about a name.'),
    (-4, 'named',  '(,)',           'assumed', -1, 'For the refusals below.');
INSERT INTO naming (id, entity, name, instrument) VALUES
    (-1, -1, 'Example Dental', NULL), (-2, -1, 'Example Oral', -2);

DO $$
BEGIN
    ASSERT (SELECT array_agg(n.name) = '{Example Oral}' FROM naming n JOIN claim c ON c.id = n.id
            WHERE n.entity = -1 AND c.valid @> date '2026-01-01'), 'it should have its new name by then';
    ASSERT (SELECT count(DISTINCT entity) = 1 FROM naming WHERE name IN ('Example Dental', 'Example Oral')),
           'both names should lead to the same organisation';
    RAISE NOTICE 'ok: a renamed organisation is still the same one';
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

-- 23514 check, 23503 foreign key
SELECT pg_temp.refuses('a blank name',
    $q$INSERT INTO naming (id, entity, name) VALUES (-4, -1, ' ')$q$, '23514');
SELECT pg_temp.refuses('a name that hangs on another sort of claim',
    $q$INSERT INTO naming (id, entity, name) VALUES (-3, -1, 'Example')$q$, '23503');
SELECT pg_temp.refuses('a name given by an organisation rather than an instrument',
    $q$INSERT INTO naming (id, entity, name, instrument) VALUES (-4, -1, 'Example', -1)$q$, '23503');

ROLLBACK;
