-- Tests for entities.sql. Run on a scratch database: everything is rolled back.
-- psql -v ON_ERROR_STOP=1 -f tests/entities.sql
-- Fixture ids are negative so they can never clash with real rows.
BEGIN;

INSERT INTO entity (id, kind, name) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'organisation', 'Austin Health'),
    (-2, 'role',         'Board chair, Austin Health'),
    (-3, 'person',       'Person A'),
    (-4, 'role',         'Person A, as themselves'),
    (-5, 'activity',     'Austin virtual wards'),
    (-6, 'technology',   'Virtual ward model of care'),
    (-7, 'instrument',   'Statement of Priorities, Austin Health'),
    (-8, 'role',         'A second ego role for Person A');

-- These should all succeed.
INSERT INTO organisation (id) VALUES (-1);
INSERT INTO person       (id) VALUES (-3);
INSERT INTO activity     (id) VALUES (-5);
INSERT INTO technology   (id) VALUES (-6);
INSERT INTO instrument   (id) VALUES (-7);
INSERT INTO role (id, organisation) VALUES (-2, -1);
INSERT INTO role (id, person)       VALUES (-4, -3);

-- These should all be refused, each for the stated reason.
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
SELECT pg_temp.refuses('an organisation filed as a person',
    'INSERT INTO person (id) VALUES (-1)', '23503');
SELECT pg_temp.refuses('a kind that does not exist',
    'INSERT INTO entity (id, kind, name) OVERRIDING SYSTEM VALUE VALUES (-9, ''matter'', ''x'')', '23503');
SELECT pg_temp.refuses('a role that belongs to nobody',
    'INSERT INTO role (id) VALUES (-8)', '23514');
SELECT pg_temp.refuses('a role that belongs to an organisation and a person',
    'INSERT INTO role (id, organisation, person) VALUES (-8, -1, -3)', '23514');
SELECT pg_temp.refuses('a second ego role for one person',
    'INSERT INTO role (id, person) VALUES (-8, -3)', '23505');
SELECT pg_temp.refuses('a role belonging to an activity',
    'INSERT INTO role (id, organisation) VALUES (-8, -5)', '23503');
SELECT pg_temp.refuses('changing an entity''s kind once it is filed',
    'UPDATE entity SET kind = ''organisation'' WHERE id = -5', '23503');

ROLLBACK;
