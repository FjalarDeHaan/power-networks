-- Tests for powers.sql. Everything is rolled back.
-- psql -v ON_ERROR_STOP=1 -f tests/powers.sql
-- All people, organisations and instruments here are invented.
-- Fixture ids are negative so they can never clash with real rows.
BEGIN;

INSERT INTO entity (id, kind, name) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'organisation', 'Example Government'),
    (-2, 'organisation', 'East Health'),
    (-3, 'organisation', 'West Health'),
    (-4, 'role', 'Example Minister'),
    (-5, 'role', 'Chair of East Health'),
    (-6, 'person', 'Lee'),
    (-7, 'instrument', 'Example Act'),
    (-8, 'activity', 'Virtual triage');
INSERT INTO organisation (id) VALUES (-1), (-2), (-3);
INSERT INTO role (id, organisation) VALUES (-4, -1), (-5, -2);
INSERT INTO person (id) VALUES (-6);
INSERT INTO instrument (id) VALUES (-7);
INSERT INTO activity (id) VALUES (-8);
INSERT INTO agent (id, type, name) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'human', 'Reader One');
INSERT INTO run (id, agent, started, protocol) OVERRIDING SYSTEM VALUE VALUES
    (-1, -1, now(), 'draft');
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'can', '[2000-07-01,)', 'assumed', -1, 'The Minister may appoint the chair of East Health.'),
    (-2, 'can', '[2000-07-01,)', 'assumed', -1, 'The Minister may merge East Health and West Health.'),
    (-3, 'can', '[2000-07-01,)', 'assumed', -1, 'The Minister may enter into funding agreements.'),
    (-4, 'can', '(,)',           'assumed', -1, 'The chair can in practice pick a successor.'),
    (-5, 'can', '(,)',           'assumed', -1, 'For the refusals below.'),
    (-6, 'exists', '(,)',        'assumed', -1, 'For the refusals below.');

INSERT INTO power (id, role, instrument) VALUES
    (-1, -4, -7), (-2, -4, -7), (-3, -4, -7), (-4, -5, NULL);
INSERT INTO act (id, power, verb, kind, object) OVERRIDING SYSTEM VALUE VALUES
    (-9, -1, 'appoint',   'role',         -5),
    (-8, -2, 'dissolve',  'organisation', -2),
    (-7, -2, 'dissolve',  'organisation', -3),
    (-6, -2, 'establish', 'organisation', NULL),
    (-5, -3, 'establish', 'instrument',   NULL),
    (-4, -4, 'appoint',   'role',         -5);
SET CONSTRAINTS ALL IMMEDIATE;
DO $$
BEGIN
    ASSERT (SELECT acts = 'dissolve East Health + dissolve West Health + establish (any organisation)'
                   AND holder = 'Example Minister' AND instrument = 'Example Act'
            FROM power_summary WHERE id = -2), 'the summary misreads the merger';
    ASSERT (SELECT acts = 'establish (any instrument)' FROM power_summary WHERE id = -3),
           'the summary misreads the funding';
    ASSERT (SELECT instrument IS NULL FROM power_summary WHERE id = -4),
           'an unconferred power should show no instrument';
    RAISE NOTICE 'ok: accepted, an appointment, a merger, funding and an unconferred power';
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

-- 23503 foreign key, 23505 unique, 23514 check
SELECT pg_temp.refuses('a power that does nothing',
    $q$INSERT INTO power (id, role) VALUES (-5, -4)$q$, '23514');
SELECT pg_temp.refuses('taking away all that a power does',
    $q$DELETE FROM act WHERE power = -2$q$, '23514');
SELECT pg_temp.refuses('appointing an organisation',
    $q$INSERT INTO act (power, verb, kind, object) VALUES (-1, 'appoint', 'organisation', -2)$q$, '23514');
SELECT pg_temp.refuses('establishing an activity by decree',
    $q$INSERT INTO act (power, verb, kind, object) VALUES (-1, 'establish', 'activity', -8)$q$, '23514');
SELECT pg_temp.refuses('a person passed off as a role',
    $q$INSERT INTO act (power, verb, kind, object) VALUES (-1, 'remove', 'role', -6)$q$, '23503');
SELECT pg_temp.refuses('a verb outside the four',
    $q$INSERT INTO act (power, verb, kind, object) VALUES (-1, 'merge', 'organisation', -2)$q$, '23503');
SELECT pg_temp.refuses('the same act twice in one power',
    $q$INSERT INTO act (power, verb, kind, object) VALUES (-1, 'appoint', 'role', -5)$q$, '23505');
SELECT pg_temp.refuses('a power held by an organisation rather than a role',
    $q$INSERT INTO power (id, role) VALUES (-5, -1)$q$, '23503');
SELECT pg_temp.refuses('a power that hangs on another sort of claim',
    $q$INSERT INTO power (id, role) VALUES (-6, -4)$q$, '23503');

ROLLBACK;
