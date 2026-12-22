-- Tests for organisations.sql. Everything is rolled back.
-- psql -v ON_ERROR_STOP=1 -f tests/organisations.sql
-- All people and organisations here are invented.
-- Fixture ids are negative so they can never clash with real rows.
BEGIN;

INSERT INTO entity (id, kind, name) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'organisation', 'East Health'),
    (-2, 'organisation', 'Emergency Department'),
    (-3, 'organisation', 'Triage Team'),
    (-4, 'organisation', 'Example University'),
    (-5, 'organisation', 'Department of Everything'),
    (-6, 'person', 'Lee'),
    (-7, 'organisation', 'Ego-org of Lee');
INSERT INTO person (id) VALUES (-6);
INSERT INTO organisation (id, ego) VALUES
    (-1, false), (-2, false), (-3, false), (-4, false), (-5, false), (-7, true);
INSERT INTO agent (id, type, name) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'human', 'Reader One');
INSERT INTO run (id, agent, started, protocol) OVERRIDING SYSTEM VALUE VALUES
    (-1, -1, now(), 'draft');

-- Three levels, and a university department that is part of two organisations.
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'part_of', '[2000-01-01,2020-01-01)', 'assumed', -1, 'The department is part of East Health.'),
    (-2, 'part_of', '[2010-01-01,)',           'assumed', -1, 'The triage team is part of the department.'),
    (-3, 'part_of', '(,)',                     'assumed', -1, 'The Department of Everything is part of the university.'),
    (-4, 'part_of', '(,)',                     'assumed', -1, 'The Department of Everything is part of East Health.');
INSERT INTO nesting (id, part, whole) VALUES
    (-1, -2, -1), (-2, -3, -2), (-3, -5, -4), (-4, -5, -1);
-- Later, East Health becomes part of its former department. Odd, but no loop,
-- because the two were never true at once.
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-5, 'part_of', '[2020-01-01,)', 'assumed', -1, 'East Health is part of the former department.');
INSERT INTO nesting (id, part, whole) VALUES (-5, -1, -2);
SET CONSTRAINTS ALL IMMEDIATE;
DO $$
BEGIN
    ASSERT (SELECT valid = '[2010-01-01,2020-01-01)'::daterange FROM within
            WHERE part = -3 AND whole = -1), 'the team was in East Health only while both links held';
    ASSERT (SELECT count(*) = 2 FROM nesting WHERE part = -5), 'expected two parents';
    RAISE NOTICE 'ok: accepted, three levels, two parents, and a reversal over time';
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

INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-6, 'part_of', '[2015-01-01,2016-01-01)', 'assumed', -1, 'For the refusals below.');

-- 23503 foreign key, 23514 check
SELECT pg_temp.refuses('an organisation that is part of itself',
    $q$INSERT INTO nesting (id, part, whole) VALUES (-6, -1, -1)$q$, '23514');
SELECT pg_temp.refuses('a loop through three organisations',
    $q$INSERT INTO nesting (id, part, whole) VALUES (-6, -1, -3)$q$, '23514');
SELECT pg_temp.refuses('new dates that close a loop',
    $q$UPDATE claim SET valid = '[2000-01-01,)' WHERE id = -1$q$, '23514');
SELECT pg_temp.refuses('a person nested instead of given a role',
    $q$INSERT INTO nesting (id, part, whole) VALUES (-6, -7, -1)$q$, '23514');
SELECT pg_temp.refuses('an ego-org with parts',
    $q$INSERT INTO nesting (id, part, whole) VALUES (-6, -2, -7)$q$, '23514');
SELECT pg_temp.refuses('a person as part of an organisation',
    $q$INSERT INTO nesting (id, part, whole) VALUES (-6, -6, -1)$q$, '23503');

ROLLBACK;
