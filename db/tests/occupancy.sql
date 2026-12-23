-- Tests for occupancy.sql. Everything is rolled back.
-- psql -v ON_ERROR_STOP=1 -f tests/occupancy.sql
-- All people and organisations here are invented.
-- Fixture ids are negative so they can never clash with real rows.
BEGIN;

INSERT INTO entity (id, kind, name) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'organisation', 'Example Health'),
    (-2, 'role', 'Chair of Example Health'),
    (-3, 'role', 'Director of Example Health, slot 1'),
    (-4, 'person', 'Lee'), (-5, 'person', 'Kim'),
    (-6, 'organisation', 'Example Consortium'), (-7, 'role', 'Member of Example Consortium');
INSERT INTO organisation (id) VALUES (-1), (-6);
INSERT INTO role (id, organisation) VALUES (-2, -1), (-3, -1), (-7, -6);
INSERT INTO person (id) VALUES (-4), (-5);
INSERT INTO agent (id, type, name) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'human', 'Reader One');
INSERT INTO run (id, agent, started, protocol) OVERRIDING SYSTEM VALUE VALUES
    (-1, -1, now(), 'draft');

-- Lee is both director and chair. Kim follows Lee as director the day Lee leaves.
-- Example Health is itself a member of a consortium.
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'occupies', '[2020-07-01,2023-07-01)', 'assumed', -1, 'Lee is a director.'),
    (-2, 'occupies', '[2021-07-01,2023-07-01)', 'assumed', -1, 'Lee is the chair.'),
    (-3, 'occupies', '[2023-07-01,)',           'assumed', -1, 'Kim is a director.'),
    (-7, 'occupies', '[2022-01-01,)',           'assumed', -1, 'Example Health is a member of the consortium.');
INSERT INTO occupancy (id, person, role) VALUES (-1, -4, -3), (-2, -4, -2), (-3, -5, -3);
INSERT INTO occupancy (id, organisation, role) VALUES (-7, -1, -7);
DO $$
BEGIN
    ASSERT (SELECT count(*) = 0 FROM clash), 'a clash where there is none';
    RAISE NOTICE 'ok: accepted, one person in two roles, a handover, and an organisation as member';
END $$;

-- A second claim says Kim was already the chair in Lee's last year.
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-4, 'occupies', '[2022-07-01,)', 'assumed', -1, 'Kim is the chair.');
INSERT INTO occupancy (id, person, role) VALUES (-4, -5, -2);
DO $$
BEGIN
    ASSERT (SELECT count(*) = 1 FROM clash), 'expected exactly one clash';
    ASSERT (SELECT role = -2 AND valid = '[2022-07-01,2023-07-01)'::daterange FROM clash),
           'clash has the wrong role or dates';
    RAISE NOTICE 'ok: contradiction accepted, and shown as a clash';
END $$;

-- The chair was vacant before Lee, which is fine. A third claim says it was
-- still vacant during Lee's first months, which is not.
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-8, 'vacant', '[2021-01-01,2021-07-01)', 'assumed', -1, 'There is no chair.');
INSERT INTO vacancy (id, role) VALUES (-8, -2);
DO $$
BEGIN
    ASSERT (SELECT count(*) = 1 FROM clash), 'a vacancy that ends in time is no clash';
    RAISE NOTICE 'ok: accepted, a vacancy that is then filled';
END $$;
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-9, 'vacant', '[2021-06-01,2021-10-01)', 'assumed', -1, 'There is still no chair.');
INSERT INTO vacancy (id, role) VALUES (-9, -2);
DO $$
BEGIN
    ASSERT (SELECT count(*) = 2 FROM clash), 'expected one more clash, and none between the two vacancies';
    ASSERT (SELECT count(*) = 1 FROM clash WHERE valid = '[2021-07-01,2021-10-01)'::daterange),
           'the clash with the vacancy has the wrong dates';
    RAISE NOTICE 'ok: filled and vacant at once is shown as a clash';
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
    (-5, 'occupies', '(,)', 'assumed', -1, 'For the refusals below.'),
    (-6, 'exists',   '(,)', 'assumed', -1, 'For the refusals below.');

-- 23503 foreign key, 23514 check
SELECT pg_temp.refuses('an organisation filed as a person holding a role',
    $q$INSERT INTO occupancy (id, person, role) VALUES (-5, -1, -2)$q$, '23503');
SELECT pg_temp.refuses('a role held by nobody',
    $q$INSERT INTO occupancy (id, role) VALUES (-5, -2)$q$, '23514');
SELECT pg_temp.refuses('one claim that puts two occupants in a role',
    $q$INSERT INTO occupancy (id, person, organisation, role) VALUES (-5, -4, -6, -2)$q$, '23514');
SELECT pg_temp.refuses('a person occupying an organisation',
    $q$INSERT INTO occupancy (id, person, role) VALUES (-5, -4, -1)$q$, '23503');
SELECT pg_temp.refuses('an occupancy that hangs on another sort of claim',
    $q$INSERT INTO occupancy (id, person, role) VALUES (-6, -4, -2)$q$, '23503');
SELECT pg_temp.refuses('a vacancy in something that is not a role',
    $q$INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE
       VALUES (-10, 'vacant', '(,)', 'assumed', -1, 'x');
       INSERT INTO vacancy (id, role) VALUES (-10, -1)$q$, '23503');

ROLLBACK;
