-- Tests for powers held by virtue of a status (powers.sql).
-- Everything is rolled back.
-- psql -v ON_ERROR_STOP=1 -f tests/virtue.sql
-- All organisations, statuses and instruments here are invented.
-- Fixture ids are negative so they can never clash with real rows.
BEGIN;

INSERT INTO entity (id, kind, name) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'organisation', 'Example Government'),
    (-2, 'organisation', 'East Health'),
    (-3, 'organisation', 'West Health'),
    (-4, 'organisation', 'Private Hospital'),
    (-5, 'role', 'Example Minister'),
    (-6, 'role', 'Governing body of East Health'),
    (-7, 'role', 'Governing body of West Health'),
    (-8, 'role', 'Governing body of Private Hospital'),
    (-9, 'role', 'Chief executive of East Health'),
    (-10, 'role', 'Chief executive of West Health'),
    (-11, 'role', 'Chief executive of Private Hospital'),
    (-12, 'instrument', 'Example Act');
INSERT INTO organisation (id) VALUES (-1), (-2), (-3), (-4);
INSERT INTO role (id, organisation) VALUES
    (-5, -1), (-6, -2), (-7, -3), (-8, -4), (-9, -2), (-10, -3), (-11, -4);
INSERT INTO instrument (id) VALUES (-12);
INSERT INTO agent (id, type, name) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'human', 'Reader One');
INSERT INTO run (id, agent, started, protocol) OVERRIDING SYSTEM VALUE VALUES
    (-1, -1, now(), 'draft');
INSERT INTO status (name, kind, description) VALUES
    ('example service',         'organisation', 'A health service on the example list.'),
    ('example board',           'role',         'The role of governing an organisation.'),
    ('example chief executive', 'role',         'The role of running an organisation.'),
    ('example order',           'instrument',   'An order that changes the example list.');

-- Offices: which roles count as boards and chief executives.
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE
SELECT id, 'counts_as', '(,)', 'assumed', -1, 'The role has this office.' FROM unnest('{-13,-11,-10,-9,-8,-7}'::bigint[]) id;
INSERT INTO standing (id, entity, kind, status) VALUES
    (-13, -6, 'role', 'example board'), (-7, -7, 'role', 'example board'), (-8, -8, 'role', 'example board'),
    (-9, -9, 'role', 'example chief executive'), (-10, -10, 'role', 'example chief executive'),
    (-11, -11, 'role', 'example chief executive');

INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-2, 'counts_as', '[2000-01-01,)',           'assumed', -1, 'East Health is an example service.'),
    (-3, 'counts_as', '[2010-01-01,2020-01-01)', 'assumed', -1, 'West Health was one for ten years.'),
    (-1, 'can',       '[2005-01-01,)',           'assumed', -1, 'The board of an example service may appoint its chief executive.'),
    (-4, 'can',       '[2005-01-01,)',           'assumed', -1, 'The Minister may put organisations on the list.'),
    (-6, 'can',       '[2005-01-01,)',           'assumed', -1, 'The Minister may take organisations off the list.'),
    (-5, 'can',       '(,)',                     'assumed', -1, 'For the refusals below.');
INSERT INTO standing (id, entity, kind, status, instrument) VALUES
    (-2, -2, 'organisation', 'example service', -12),
    (-3, -3, 'organisation', 'example service', -12);
INSERT INTO power (id, office, virtue, instrument) VALUES (-1, 'example board', 'example service', -12);
INSERT INTO power (id, role, instrument) VALUES (-4, -5, -12), (-6, -5, -12);
INSERT INTO act (id, power, verb, kind, status, own) OVERRIDING SYSTEM VALUE VALUES
    (-1, -1, 'appoint',   'role',       'example chief executive', true),
    (-2, -4, 'establish', 'instrument', 'example order',           false),
    (-3, -6, 'establish', 'instrument', 'example order',           false);
INSERT INTO conferral (act, status) VALUES (-2, 'example service');
INSERT INTO conferral (act, status, positive) VALUES (-3, 'example service', false);
SET CONSTRAINTS ALL IMMEDIATE;

DO $$
BEGIN
    ASSERT (SELECT holder = 'any example board' AND by_virtue_of = 'example service'
                   AND acts = 'appoint (own example chief executive)'
            FROM power_summary WHERE id = -1), 'the summary misreads the rule';
    ASSERT (SELECT may_confer = 'example service' FROM power_summary WHERE id = -4),
           'the summary misses what the order may confer';
    ASSERT (SELECT may_confer IS NULL AND may_withdraw = 'example service' FROM power_summary WHERE id = -6),
           'the summary mixes up conferring and withdrawing';
    RAISE NOTICE 'ok: an order may confer a status, or withdraw it';
    ASSERT (SELECT count(*) = 2 FROM holding WHERE power = -1), 'two boards should hold the power';
    ASSERT (SELECT valid = '[2010-01-01,2020-01-01)'::daterange FROM holding WHERE power = -1 AND role = -7),
           'the board of West Health holds it only while West Health has the status';
    RAISE NOTICE 'ok: one rule, two boards, each while its organisation has the status';
    ASSERT (SELECT count(*) = 2 FROM reach WHERE power = -1), 'each board should reach one chief executive';
    ASSERT (SELECT object = -9 FROM reach WHERE power = -1 AND role = -6), 'a board should reach its own';
    RAISE NOTICE 'ok: each board can appoint its own chief executive only';
END $$;

-- What if the private hospital were put on the list?
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-12, 'counts_as', '[2027-01-01,)', 'synthetic', -1, 'What if the private hospital were listed?');
INSERT INTO standing (id, entity, kind, status) VALUES (-12, -4, 'organisation', 'example service');
DO $$
BEGIN
    ASSERT (SELECT object = -11 AND valid = '[2027-01-01,)'::daterange
            FROM reach WHERE power = -1 AND role = -8), 'the new board should gain the power';
    RAISE NOTICE 'ok: one new status, and a new board has a power nobody wrote down';
END $$;

-- Powers open to anyone, or to anyone with a certain status, and a proprietor
-- who may apply for the own establishment only.
SET CONSTRAINTS ALL DEFERRED;
INSERT INTO entity (id, kind, name) OVERRIDING SYSTEM VALUE VALUES
    (-91, 'person', 'Example Kim'), (-92, 'organisation', 'Kim as such'), (-93, 'role', 'Kim, in their own right'),
    (-94, 'person', 'Example Lee'), (-95, 'organisation', 'Lee as such'), (-96, 'role', 'Lee, in their own right');
INSERT INTO person (id) VALUES (-91), (-94);
INSERT INTO organisation (id, ego) VALUES (-92, true), (-95, true);
INSERT INTO role (id, organisation) VALUES (-93, -92), (-96, -95);
INSERT INTO status (name, kind, description) VALUES
    ('example applicant', 'organisation', 'It has applied.'),
    ('example heir',      'organisation', 'Represents someone who died.');
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-91, 'can', '(,)', 'assumed', -1, 'Anyone may apply.'),
    (-92, 'can', '(,)', 'assumed', -1, 'An heir may apply to carry on.'),
    (-93, 'counts_as', '(,)', 'assumed', -1, 'Kim is an heir.');
INSERT INTO power (id, virtue) VALUES (-91, NULL), (-92, 'example heir');
INSERT INTO act (id, power, verb, kind) OVERRIDING SYSTEM VALUE VALUES
    (-91, -91, 'establish', 'instrument'), (-92, -92, 'establish', 'instrument');
INSERT INTO conferral (act, status, own) VALUES (-91, 'example applicant', true), (-92, 'example applicant', false);
INSERT INTO standing (id, entity, kind, status) VALUES (-93, -92, 'organisation', 'example heir');
SET CONSTRAINTS ALL IMMEDIATE;
DO $$
BEGIN
    ASSERT (SELECT array_agg(role ORDER BY role DESC) = '{-93,-96}' FROM holding WHERE power = -91),
           'anyone should mean every person in their own right, and no other role';
    ASSERT (SELECT array_agg(role) = '{-93}' FROM holding WHERE power = -92), 'only the heir should hold it';
    RAISE NOTICE 'ok: a power open to anyone, or to anyone with a status';
    ASSERT (SELECT holder = 'anyone' AND may_confer = 'example applicant (own)' FROM power_summary WHERE id = -91),
           'the summary misreads a power open to anyone';
    RAISE NOTICE 'ok: applying for the own organisation only';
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
SELECT pg_temp.refuses('a power of a role and an office at once',
    $q$INSERT INTO power (id, role, office) VALUES (-5, -5, 'example board')$q$, '23514');
SELECT pg_temp.refuses('conferring the status of a person on the own organisation',
    $q$INSERT INTO conferral (act, status, own) VALUES (-92, 'example board', true)$q$, '23503');
SELECT pg_temp.refuses('a power held by a status of organisations',
    $q$INSERT INTO power (id, office) VALUES (-5, 'example service')$q$, '23503');
SELECT pg_temp.refuses('a power by virtue of the status of a role',
    $q$INSERT INTO power (id, role, virtue) VALUES (-5, -5, 'example board')$q$, '23503');
SELECT pg_temp.refuses('conferring a status by appointing someone',
    $q$INSERT INTO conferral (act, status) VALUES (-1, 'example service')$q$, '23503');
SELECT pg_temp.refuses('an organisation as an own object',
    $q$INSERT INTO act (power, verb, kind, status, own) VALUES (-4, 'dissolve', 'organisation', 'example service', true)$q$, '23514');

ROLLBACK;
