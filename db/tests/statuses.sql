-- Tests for statuses.sql, and for powers over a status.
-- Everything is rolled back.
-- psql -v ON_ERROR_STOP=1 -f tests/statuses.sql
-- All organisations, statuses and instruments here are invented.
-- Fixture ids are negative so they can never clash with real rows.
BEGIN;

INSERT INTO entity (id, kind, name) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'organisation', 'Example Government'),
    (-2, 'organisation', 'East Health'),
    (-3, 'organisation', 'West Health'),
    (-4, 'organisation', 'Example Insurance'),
    (-5, 'role', 'Example Minister'),
    (-6, 'instrument', 'Example Act'),
    (-7, 'instrument', 'Listing Order 2010');
INSERT INTO organisation (id) VALUES (-1), (-2), (-3), (-4);
INSERT INTO role (id, organisation) VALUES (-5, -1);
INSERT INTO instrument (id) VALUES (-6), (-7);
INSERT INTO agent (id, type, name) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'human', 'Reader One');
INSERT INTO run (id, agent, started, protocol) OVERRIDING SYSTEM VALUE VALUES
    (-1, -1, now(), 'draft');
INSERT INTO status (name, kind, description) VALUES
    ('example service',   'organisation', 'A health service on the example list.'),
    ('example agreement', 'instrument',   'An agreement to fund an example service.');
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'counts_as', '[2000-01-01,)',           'assumed', -1, 'East Health is an example service.'),
    (-2, 'counts_as', '[2010-01-01,2020-01-01)', 'assumed', -1, 'West Health was one for ten years.'),
    (-3, 'can',       '[2005-01-01,)',           'assumed', -1, 'The Minister may merge any two example services.'),
    (-4, 'can',       '[2005-01-01,)',           'assumed', -1, 'The Minister may enter into example agreements.'),
    (-5, 'counts_as', '(,)',                     'assumed', -1, 'For the refusals below.');
INSERT INTO standing (id, entity, kind, status, instrument) VALUES
    (-1, -2, 'organisation', 'example service', -6),
    (-2, -3, 'organisation', 'example service', -7);
INSERT INTO power (id, role, instrument) VALUES (-3, -5, -6), (-4, -5, -6);
INSERT INTO act (id, power, verb, kind, status) OVERRIDING SYSTEM VALUE VALUES
    (-5, -3, 'dissolve',  'organisation', 'example service'),
    (-4, -3, 'dissolve',  'organisation', 'example service'),
    (-3, -3, 'establish', 'organisation', 'example service'),
    (-2, -4, 'establish', 'instrument',   'example agreement');
SET CONSTRAINTS ALL IMMEDIATE;

DO $$
BEGIN
    ASSERT (SELECT acts = 'dissolve (any example service) + dissolve (any example service) + establish (any example service)'
            FROM power_summary WHERE id = -3), 'the summary misreads the limits';
    ASSERT (SELECT acts = 'establish (any example agreement)' FROM power_summary WHERE id = -4),
           'the summary misreads the funding';
    RAISE NOTICE 'ok: accepted, powers limited by a status';
    ASSERT (SELECT valid = '[2005-01-01,)'::daterange FROM reach WHERE power = -3 AND object = -2),
           'the power should reach East Health from the day it exists';
    ASSERT (SELECT valid = '[2010-01-01,2020-01-01)'::daterange FROM reach WHERE power = -3 AND object = -3),
           'the power should reach West Health only while it has the status';
    ASSERT (SELECT count(*) = 0 FROM reach WHERE object = -4), 'the insurer should be out of reach';
    RAISE NOTICE 'ok: gaining or losing a status shifts the powers';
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

-- 23503 foreign key, 23514 check
SELECT pg_temp.refuses('a role with the status of an organisation',
    $q$INSERT INTO standing (id, entity, kind, status) VALUES (-5, -5, 'role', 'example service')$q$, '23503');
SELECT pg_temp.refuses('a status we have not described',
    $q$INSERT INTO standing (id, entity, kind, status) VALUES (-5, -2, 'organisation', 'splendid')$q$, '23503');
SELECT pg_temp.refuses('a status conferred by an organisation rather than an instrument',
    $q$INSERT INTO standing (id, entity, kind, status, instrument) VALUES (-5, -2, 'organisation', 'example service', -1)$q$, '23503');
SELECT pg_temp.refuses('an act that names both an object and a status',
    $q$INSERT INTO act (power, verb, kind, object, status) VALUES (-3, 'dissolve', 'organisation', -2, 'example service')$q$, '23514');
SELECT pg_temp.refuses('establishing an organisation that counts as an agreement',
    $q$INSERT INTO act (power, verb, kind, status) VALUES (-3, 'establish', 'organisation', 'example agreement')$q$, '23503');

ROLLBACK;
