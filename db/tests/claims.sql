-- Tests for claims.sql. Everything is rolled back.
-- psql -v ON_ERROR_STOP=1 -f tests/claims.sql
-- All documents and passages here are invented.
-- Fixture ids are negative so they can never clash with real rows.
BEGIN;

INSERT INTO entity (id, kind, name) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'organisation', 'Example Health');
INSERT INTO source (id, title, retrieved, hash) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'Example Act', now(), repeat('a', 64));
INSERT INTO agent (id, type, name) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'model', 'model-x'), (-2, 'human', 'Reader One');
INSERT INTO run (id, agent, started, protocol) OVERRIDING SYSTEM VALUE VALUES
    (-1, -1, now(), 'draft'), (-2, -2, now(), 'draft');
INSERT INTO fragment (id, source, locator, hash, run) OVERRIDING SYSTEM VALUE VALUES
    (-1, -1, 's 1', repeat('b', 64), -1);

-- A sourced claim, entered before its evidence, then checked.
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'exists', '[2000-07-01,)', 'stated', -1, 'Example Health exists.');
INSERT INTO existence (id, entity) VALUES (-1, -1);
INSERT INTO evidence (claim, fragment, function) VALUES (-1, -1, 'establishes');
-- An assumed claim needs no evidence.
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-2, 'exists', '(,)', 'assumed', -1, 'Example Health always existed.');
-- A second reader disagrees.
INSERT INTO review (claim, run, agrees) VALUES (-1, -2, false);
SET CONSTRAINTS ALL IMMEDIATE;
DO $$ BEGIN RAISE NOTICE 'ok: accepted, sourced, assumed and reviewed claims'; END $$;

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

-- 23502 not null, 23503 foreign key, 23514 check
SELECT pg_temp.refuses('a stated claim without evidence',
    $q$INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE
       VALUES (-3, 'exists', '[2000-01-01,)', 'stated', -1, 'x')$q$, '23514');
SELECT pg_temp.refuses('removing the only evidence for a claim',
    $q$DELETE FROM evidence WHERE claim = -1$q$, '23514');
SELECT pg_temp.refuses('relabelling an assumption as stated, without evidence',
    $q$UPDATE claim SET ground = 'stated' WHERE id = -2$q$, '23514');
SELECT pg_temp.refuses('a claim that is never true',
    $q$INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE
       VALUES (-3, 'exists', 'empty', 'assumed', -1, 'x')$q$, '23514');
SELECT pg_temp.refuses('a predicate the theory does not have',
    $q$INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE
       VALUES (-3, 'influences', '(,)', 'assumed', -1, 'x')$q$, '23503');
SELECT pg_temp.refuses('a claim that is not put into words',
    $q$INSERT INTO claim (id, predicate, valid, ground, run) OVERRIDING SYSTEM VALUE
       VALUES (-3, 'exists', '(,)', 'assumed', -1)$q$, '23502');
SELECT pg_temp.refuses('a claim with a blank description',
    $q$UPDATE claim SET description = '  ' WHERE id = -1$q$, '23514');

ROLLBACK;
