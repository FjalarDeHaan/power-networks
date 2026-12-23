-- Tests for obligations.sql. Everything is rolled back.
-- psql -v ON_ERROR_STOP=1 -f tests/obligations.sql
-- The rules follow sections 58, 63A and 65V of the Health Services Act 1988
-- (Vic), simplified. Fixture ids are negative so they can never clash.
BEGIN;

INSERT INTO entity (id, kind, name) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'organisation', 'Example Government'),
    (-2, 'role', 'Example Minister'),
    (-3, 'role', 'Example Secretary'),
    (-4, 'activity', 'Patient care'),
    (-5, 'role', 'Example auditor');
INSERT INTO organisation (id) VALUES (-1);
INSERT INTO role (id, organisation) VALUES (-2, -1), (-3, -1), (-5, -1);
INSERT INTO activity (id) VALUES (-4);
INSERT INTO agent (id, type, name) OVERRIDING SYSTEM VALUE VALUES (-1, 'human', 'Reader One');
INSERT INTO run (id, agent, started, protocol) OVERRIDING SYSTEM VALUE VALUES (-1, -1, now(), 'draft');
INSERT INTO status (name, kind, description) VALUES
    ('example hospital',          'organisation', 'A hospital on the example list.'),
    ('failing in care',           'organisation', 'It does not provide safe care.'),
    ('needs an administrator',    'organisation', 'The Minister recommended an administrator for it.'),
    ('insolvent',                 'person',       'Insolvent under administration.'),
    ('recommended for removal',   'person',       'The Minister recommended removing them.');

INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'must', '(,)', 'assumed', -1, 'A hospital must provide safe care.'),
    (-2, 'can',  '(,)', 'assumed', -1, 'The Minister may recommend an administrator, if satisfied that it fails to.'),
    (-3, 'can',  '(,)', 'assumed', -1, 'The auditor may find that it fails to.'),
    (-4, 'can',  '(,)', 'assumed', -1, 'The Minister may recommend removing a director.'),
    (-5, 'must', '(,)', 'assumed', -1, 'The Minister must recommend removing an insolvent director.'),
    (-6, 'must', '(,)', 'assumed', -1, 'The Minister must recommend an administrator for a failing hospital. Invented.'),
    (-7, 'must', '(,)', 'assumed', -1, 'For the refusals below.');
INSERT INTO power (id, role) VALUES (-2, -2), (-3, -5), (-4, -2);
INSERT INTO act (id, power, verb, kind) OVERRIDING SYSTEM VALUE VALUES
    (-2, -2, 'establish', 'instrument'), (-3, -3, 'establish', 'instrument'), (-4, -4, 'establish', 'instrument');
INSERT INTO conferral (act, status) VALUES
    (-2, 'needs an administrator'), (-3, 'failing in care'), (-4, 'recommended for removal');
INSERT INTO condition (act, about, kind, status, discretion, confers) VALUES
    (-2, 'recipient', 'organisation', 'failing in care', true, 'needs an administrator');
INSERT INTO obligation (id, virtue, activity, breach) VALUES (-1, 'example hospital', -4, 'failing in care');
INSERT INTO obligation (id, role, power, about, given) VALUES (-5, -2, -4, 'recipient', 'insolvent');
SET CONSTRAINTS ALL IMMEDIATE;

DO $$
BEGIN
    ASSERT (SELECT bearer = 'any example hospital' AND by_virtue_of IS NULL AND demand = 'must provide: Patient care'
            FROM obligation_summary WHERE id = -1), 'the summary misreads the duty of care';
    ASSERT (SELECT demand = 'must use: establish (any instrument)' AND given = 'recipient is insolvent'
            FROM obligation_summary WHERE id = -5), 'the summary misreads the duty to recommend';
    RAISE NOTICE 'ok: an organisation must provide an activity, a role must use a power';
    ASSERT (SELECT power = -2 AND judge AND compelled IS NULL FROM liability WHERE obligation = -1),
           'failing in care should open the power to recommend an administrator, with the Minister as judge';
    RAISE NOTICE 'ok: the liability follows from the power of the enforcer';
    ASSERT (SELECT array_agg(obligation) = '{-5}' FROM unenforced), 'nobody can make the Minister recommend it';
    RAISE NOTICE 'ok: an obligation that nobody can enforce';
    ASSERT (SELECT w.role = -5 FROM obligation o JOIN conferral f ON f.status = o.breach
            JOIN act a ON a.id = f.act JOIN power w ON w.id = a.power WHERE o.id = -1),
           'the auditor should be the one who can find a breach';
    RAISE NOTICE 'ok: who can find a breach';
END $$;

-- What if the Minister had to act on it?
INSERT INTO obligation (id, role, power, about, given) VALUES (-6, -2, -2, 'recipient', 'failing in care');
DO $$
BEGIN
    ASSERT (SELECT compelled = -6 FROM liability WHERE obligation = -1), 'the enforcer should be compelled';
    ASSERT EXISTS (SELECT FROM unenforced WHERE obligation = -6), 'and that is where the chain should end';
    RAISE NOTICE 'ok: a chain of obligations, and where it ends';
END $$;

-- Must an organisation do it in a certain way, or not use a technology at all?
INSERT INTO entity (id, kind, name) OVERRIDING SYSTEM VALUE VALUES (-6, 'technology', 'Example record system');
INSERT INTO technology (id) VALUES (-6);
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-8, 'must', '(,)', 'assumed', -1, 'A hospital must provide care by means of the record system. Invented.'),
    (-9, 'must', '(,)', 'assumed', -1, 'A hospital must not use the record system, whatever for. Invented.');
INSERT INTO obligation (id, virtue, positive, activity, technology) VALUES
    (-8, 'example hospital', true, -4, -6), (-9, 'example hospital', false, NULL, -6);
DO $$
BEGIN
    ASSERT (SELECT demand = 'must provide: Patient care by means of Example record system'
            FROM obligation_summary WHERE id = -8), 'the summary misreads the means';
    ASSERT (SELECT demand = 'must not provide: (any activity) by means of Example record system'
            FROM obligation_summary WHERE id = -9), 'the summary misreads the ban on a technology';
    RAISE NOTICE 'ok: an obligation can name the means, with or without the activity';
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

-- 23514 check
SELECT pg_temp.refuses('an obligation that nobody bears',
    $q$INSERT INTO obligation (id, activity) VALUES (-7, -4)$q$, '23514');
SELECT pg_temp.refuses('a role that must provide an activity',
    $q$INSERT INTO obligation (id, role, activity) VALUES (-7, -2, -4)$q$, '23514');
SELECT pg_temp.refuses('an organisation that must use a power',
    $q$INSERT INTO obligation (id, organisation, power) VALUES (-7, -1, -2)$q$, '23514');
SELECT pg_temp.refuses('a role that must use a technology',
    $q$INSERT INTO obligation (id, role, technology) VALUES (-7, -2, -6)$q$, '23514');
SELECT pg_temp.refuses('a trigger without saying about whom',
    $q$INSERT INTO obligation (id, role, power, given) VALUES (-7, -2, -4, 'insolvent')$q$, '23514');

ROLLBACK;
