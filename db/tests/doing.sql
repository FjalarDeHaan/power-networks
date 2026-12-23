-- Tests for doing.sql. Everything is rolled back.
-- psql -v ON_ERROR_STOP=1 -f tests/doing.sql
-- All organisations, activities and technologies here are invented.
-- Fixture ids are negative so they can never clash with real rows.
BEGIN;

INSERT INTO entity (id, kind, name) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'organisation', 'East Health'),
    (-2, 'organisation', 'Emergency Department'),
    (-3, 'organisation', 'Virtual Triage Team'),
    (-4, 'activity',     'Emergency care'),
    (-5, 'activity',     'Virtual triage'),
    (-6, 'technology',   'Video consultation'),
    (-7, 'organisation', 'Start-up');
INSERT INTO organisation (id) VALUES (-1), (-2), (-3), (-7);
INSERT INTO activity (id) VALUES (-4), (-5);
INSERT INTO technology (id) VALUES (-6);
INSERT INTO agent (id, type, name) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'human', 'Reader One');
INSERT INTO run (id, agent, started, protocol) OVERRIDING SYSTEM VALUE VALUES
    (-1, -1, now(), 'draft');
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'part_of',  '[2000-01-01,)',           'assumed', -1, 'The department is part of East Health.'),
    (-2, 'part_of',  '[2020-01-01,2024-01-01)', 'assumed', -1, 'The team is part of the department.'),
    (-3, 'provides', '[2000-01-01,)',           'assumed', -1, 'The department provides emergency care.'),
    (-4, 'provides', '[2019-01-01,)',           'assumed', -1, 'The team provides virtual triage.'),
    (-5, 'provides', '[2021-01-01,)',           'assumed', -1, 'The team provides virtual triage by means of video consultation.'),
    (-6, 'provides', '[2020-01-01,2022-03-01)', 'assumed', -1, 'The start-up provides emergency care.'),
    (-7, 'provides', '[2022-03-01,)',           'assumed', -1, 'The start-up has pivoted to virtual triage.'),
    (-8, 'provides', '(,)',                     'assumed', -1, 'For the refusals below.');
INSERT INTO nesting (id, part, whole) VALUES (-1, -2, -1), (-2, -3, -2);
INSERT INTO provision (id, organisation, activity) VALUES
    (-3, -2, -4), (-4, -3, -5), (-6, -7, -4), (-7, -7, -5);
INSERT INTO provision (id, organisation, activity, technology) VALUES (-5, -3, -5, -6);
SET CONSTRAINTS ALL IMMEDIATE;

DO $$
BEGIN
    ASSERT (SELECT through = -2 AND valid = '[2000-01-01,)'::daterange FROM provision_overall
            WHERE organisation = -1 AND activity = -4), 'East Health should provide emergency care, through its department';
    ASSERT (SELECT through = -3 AND valid = '[2020-01-01,2024-01-01)'::daterange FROM provision_overall
            WHERE organisation = -1 AND activity = -5 AND technology IS NULL), 'virtual triage counts only while the team is a part';
    ASSERT (SELECT valid = '[2021-01-01,2024-01-01)'::daterange FROM provision_overall
            WHERE organisation = -1 AND activity = -5 AND technology = -6), 'the technology should pass up in the same way';
    ASSERT (SELECT count(DISTINCT activity) = 1 FROM provision_overall WHERE organisation = -3),
           'a part does not do what the whole does';
    RAISE NOTICE 'ok: the whole does what its parts do, while they are parts';
    ASSERT (SELECT count(DISTINCT activity) = 2 FROM provision_overall WHERE organisation = -7),
           'the pivot should show';
    RAISE NOTICE 'ok: a start-up that pivots no longer looks the same';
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

-- 23503 foreign key
SELECT pg_temp.refuses('providing a technology',
    $q$INSERT INTO provision (id, organisation, activity) VALUES (-8, -1, -6)$q$, '23503');
SELECT pg_temp.refuses('an activity passed off as a technology',
    $q$INSERT INTO provision (id, organisation, activity, technology) VALUES (-8, -1, -4, -5)$q$, '23503');
SELECT pg_temp.refuses('a provision that hangs on another sort of claim',
    $q$INSERT INTO provision (id, organisation, activity) VALUES (-1, -1, -4)$q$, '23503');

ROLLBACK;
