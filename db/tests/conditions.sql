-- Tests for conditions.sql. Everything is rolled back.
-- psql -v ON_ERROR_STOP=1 -f tests/conditions.sql
-- The procedure follows sections 58 and 64 to 65 of the Health Services Act
-- 1988 (Vic), simplified. All organisations are invented.
-- Fixture ids are negative so they can never clash with real rows.
BEGIN;

INSERT INTO entity (id, kind, name) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'organisation', 'Example Government'),
    (-2, 'organisation', 'East Health'),
    (-3, 'organisation', 'West Health'),
    (-4, 'organisation', 'North Health'),
    (-5, 'organisation', 'South Health'),
    (-6, 'role', 'Example Secretary'),
    (-7, 'role', 'Example Minister'),
    (-8, 'role', 'Example Governor in Council'),
    (-9, 'instrument', 'Recommendation on East and West'),
    (-10, 'instrument', 'Recommendation on North and South');
INSERT INTO organisation (id) SELECT generate_series(-5, -1);
INSERT INTO role (id, organisation) VALUES (-6, -1), (-7, -1), (-8, -1);
INSERT INTO instrument (id) VALUES (-9), (-10);
INSERT INTO agent (id, type, name) OVERRIDING SYSTEM VALUE VALUES (-1, 'human', 'Reader One');
INSERT INTO run (id, agent, started, protocol) OVERRIDING SYSTEM VALUE VALUES (-1, -1, now(), 'draft');
INSERT INTO status (name, kind, description) VALUES
    ('example advice',         'instrument',   'Advice from the Secretary.'),
    ('example recommendation', 'instrument',   'A recommendation from the Minister.'),
    ('advised to merge',       'organisation', 'The Secretary advised the Minister to merge it.'),
    ('recommended to merge',   'organisation', 'The Minister recommended merging it.'),
    ('needs an administrator', 'organisation', 'The Minister recommended an administrator for it.'),
    ('failing agency',         'organisation', 'It is failing to provide an effective service.'),
    ('exempt agency',          'organisation', 'An order switches the usual test off for it.'),
    ('denominational',         'organisation', 'Controlled by a religious denomination.'),
    ('insolvent',              'person',       'Insolvent under administration.');

INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'can', '(,)', 'assumed', -1, 'The Secretary may advise merging agencies, if satisfied that care would improve.'),
    (-2, 'can', '(,)', 'assumed', -1, 'The Minister may recommend merging agencies, after that advice.'),
    (-3, 'can', '(,)', 'assumed', -1, 'The Governor in Council may merge two agencies on that recommendation.'),
    (-4, 'can', '(,)', 'assumed', -1, 'The Minister may recommend an administrator for a failing or an exempt agency.');
INSERT INTO power (id, role) VALUES (-1, -6), (-2, -7), (-3, -8), (-4, -7);
INSERT INTO act (id, power, verb, kind, status) OVERRIDING SYSTEM VALUE VALUES
    (-1, -1, 'establish', 'instrument',   'example advice'),
    (-2, -2, 'establish', 'instrument',   'example recommendation'),
    (-3, -3, 'dissolve',  'organisation', NULL),
    (-4, -3, 'dissolve',  'organisation', NULL),
    (-5, -3, 'establish', 'organisation', NULL),
    (-6, -4, 'establish', 'instrument',   'example recommendation');
INSERT INTO conferral (act, status) VALUES
    (-1, 'advised to merge'), (-2, 'recommended to merge'), (-6, 'needs an administrator');
INSERT INTO condition (act, clause, about, kind, status, positive, joint, confers) VALUES
    (-1, 1, 'recipient', 'organisation', 'denominational',       false, false, 'advised to merge'),
    (-2, 1, 'recipient', 'organisation', 'advised to merge',     true,  true,  'recommended to merge'),
    (-3, 1, 'object',    'organisation', 'recommended to merge', true,  true,  NULL),
    (-4, 1, 'object',    'organisation', 'recommended to merge', true,  true,  NULL),
    (-6, 2, 'recipient', 'organisation', 'exempt agency',        true,  false, 'needs an administrator');
INSERT INTO condition (act, clause, about, kind, status, discretion, confers) VALUES
    (-6, 1, 'recipient', 'organisation', 'failing agency', true, 'needs an administrator');
SET CONSTRAINTS ALL IMMEDIATE;

DO $$
BEGIN
    ASSERT (SELECT condition = 'object is recommended to merge (jointly)'
            FROM condition_summary WHERE act = -3), 'the summary misreads a condition';
    ASSERT (SELECT condition = 'needs an administrator recipient is failing agency (in the holder''s view) OR needs an administrator recipient is exempt agency'
            FROM condition_summary WHERE act = -6), 'the summary misreads the alternatives';
    RAISE NOTICE 'ok: conditions read back in words';
END $$;

-- Two recommendations: East with West, North with South.
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE
SELECT id, 'counts_as', '(,)', 'assumed', -1, 'Recommended for a merger.' FROM generate_series(-13, -10) id;
INSERT INTO standing (id, entity, kind, status, instrument) VALUES
    (-10, -2, 'organisation', 'recommended to merge', -9),  (-11, -3, 'organisation', 'recommended to merge', -9),
    (-12, -4, 'organisation', 'recommended to merge', -10), (-13, -5, 'organisation', 'recommended to merge', -10);

-- Which pairs can the Governor in Council merge?
CREATE TEMP VIEW pair AS
SELECT s.entity AS one, t.entity AS other, s.instrument = t.instrument AS joint
FROM condition c JOIN standing s ON s.status = c.status
JOIN condition d ON d.act = -4 JOIN standing t ON t.status = d.status AND t.entity < s.entity
WHERE c.act = -3;
DO $$
BEGIN
    ASSERT (SELECT count(*) = 6 FROM pair), 'without "joint", any of the four could be paired';
    ASSERT (SELECT count(*) = 2 FROM pair WHERE joint), 'only two pairs were recommended';
    ASSERT NOT EXISTS (SELECT FROM pair WHERE joint AND one = -2 AND other = -4), 'East and North were not';
    RAISE NOTICE 'ok: only agencies recommended together can be merged';
END $$;

-- Voluntary administration: the board of East may appoint its chief executive,
-- unless East is in administration.
INSERT INTO entity (id, kind, name) OVERRIDING SYSTEM VALUE VALUES (-20, 'role', 'Governing body of East Health');
INSERT INTO role (id, organisation) VALUES (-20, -2);
INSERT INTO status (name, kind, description) VALUES
    ('in administration', 'organisation', 'An administrator controls the company for the time being.');
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-20, 'can', '(,)', 'assumed', -1, 'The board may appoint people, unless in administration.'),
    (-21, 'counts_as', '[2025-01-01,2025-03-01)', 'assumed', -1, 'East Health is in administration.');
SET CONSTRAINTS ALL DEFERRED;
INSERT INTO power (id, role) VALUES (-20, -20);
INSERT INTO act (id, power, verb, kind) OVERRIDING SYSTEM VALUE VALUES (-20, -20, 'appoint', 'role');
-- An administrator is recommended for an agency, but fills its governing body.
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-22, 'can', '(,)', 'assumed', -1, 'The Governor in Council may replace the board, if that is recommended.');
INSERT INTO power (id, role) VALUES (-22, -8);
INSERT INTO act (id, power, verb, kind) OVERRIDING SYSTEM VALUE VALUES (-22, -22, 'remove', 'role'), (-23, -22, 'appoint', 'role');
INSERT INTO condition (act, about, kind, status, joint) VALUES
    (-22, 'host', 'organisation', 'needs an administrator', true), (-23, 'host', 'organisation', 'needs an administrator', true);
INSERT INTO condition (act, about, kind, status, positive) VALUES (-20, 'holder', 'organisation', 'in administration', false);
INSERT INTO standing (id, entity, kind, status) VALUES (-21, -2, 'organisation', 'in administration');
SET CONSTRAINTS ALL IMMEDIATE;
DO $$
BEGIN
    ASSERT (SELECT condition = 'holder is not in administration' FROM condition_summary WHERE act = -20),
           'the summary misreads a condition on the holder';
    ASSERT (SELECT condition = 'host is needs an administrator (jointly)' FROM condition_summary WHERE act = -22),
           'the summary misreads a condition on the host';
    RAISE NOTICE 'ok: a condition on the organisation whose role is filled';
    ASSERT (SELECT valid = '(,)'::daterange FROM holding WHERE power = -20), 'the board should keep its power throughout';
    ASSERT (SELECT range_agg(h.valid) - range_agg(cs.valid) = '{(,2025-01-01),[2025-03-01,)}'::datemultirange
            FROM holding h JOIN role r ON r.id = h.role
            JOIN standing s ON s.entity = r.organisation AND s.status = 'in administration'
            JOIN claim cs ON cs.id = s.id
            WHERE h.power = -20), 'the power should be usable before and after the administration';
    RAISE NOTICE 'ok: a suspended power is held but not usable, and comes back';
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
SELECT pg_temp.refuses('an occupant where nobody is appointed',
    $q$INSERT INTO condition (act, about, kind, status) VALUES (-3, 'occupant', 'person', 'insolvent')$q$, '23503');
SELECT pg_temp.refuses('an object of the wrong kind',
    $q$INSERT INTO condition (act, about, kind, status) VALUES (-3, 'object', 'person', 'insolvent')$q$, '23503');
SELECT pg_temp.refuses('a recipient of a status that is not conferred',
    $q$INSERT INTO condition (act, about, kind, status, confers) VALUES (-1, 'recipient', 'organisation', 'exempt agency', 'recommended to merge')$q$, '23503');
SELECT pg_temp.refuses('a recipient without saying of what',
    $q$INSERT INTO condition (act, about, kind, status) VALUES (-1, 'recipient', 'organisation', 'exempt agency')$q$, '23514');
SELECT pg_temp.refuses('a status given twice in a clause',
    $q$INSERT INTO condition (act, about, kind, status, positive) VALUES (-3, 'object', 'organisation', 'recommended to merge', false)$q$, '23505');
SELECT pg_temp.refuses('a host where no role is acted on',
    $q$INSERT INTO condition (act, about, kind, status) VALUES (-3, 'host', 'organisation', 'exempt agency')$q$, '23503');
SELECT pg_temp.refuses('a person as the holder''s organisation',
    $q$INSERT INTO condition (act, about, kind, status) VALUES (-3, 'holder', 'person', 'insolvent')$q$, '23514');
SELECT pg_temp.refuses('a condition on an act that does not exist',
    $q$INSERT INTO condition (act, about, kind, status) VALUES (-99, 'holder', 'organisation', 'exempt agency')$q$, '23503');
SELECT pg_temp.refuses('a discretion that one instrument must settle',
    $q$INSERT INTO condition (act, about, kind, status, joint, discretion) VALUES (-3, 'object', 'organisation', 'exempt agency', true, true)$q$, '23514');
SELECT pg_temp.refuses('jointly not being something',
    $q$INSERT INTO condition (act, about, kind, status, positive, joint) VALUES (-3, 'object', 'organisation', 'denominational', false, true)$q$, '23514');

ROLLBACK;
