-- Tests for obligations.sql and liabilities.sql. Everything is rolled back.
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
INSERT INTO obligation (id, role, power) VALUES (-5, -2, -4);
INSERT INTO condition (obligation, about, kind, status, confers) VALUES
    (-5, 'recipient', 'person', 'insolvent', 'recommended for removal');
SET CONSTRAINTS ALL IMMEDIATE;

DO $$
BEGIN
    ASSERT (SELECT bearer = 'any example hospital' AND by_virtue_of IS NULL AND demand = 'must provide: Patient care'
            FROM obligation_summary WHERE id = -1), 'the summary misreads the duty of care';
    ASSERT (SELECT demand = 'must use: establish (any instrument)' FROM obligation_summary WHERE id = -5)
       AND (SELECT condition = 'recommended for removal recipient is insolvent'
            FROM condition_summary WHERE obligation = -5), 'the summary misreads the duty to recommend';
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
INSERT INTO obligation (id, role, power) VALUES (-6, -2, -2);
INSERT INTO condition (obligation, about, kind, status, confers) VALUES
    (-6, 'recipient', 'organisation', 'failing in care', 'needs an administrator');
DO $$
BEGIN
    ASSERT (SELECT compelled = -6 FROM liability WHERE obligation = -1), 'the enforcer should be compelled';
    ASSERT EXISTS (SELECT FROM unenforced WHERE obligation = -6), 'and that is where the chain should end';
    RAISE NOTICE 'ok: a chain of obligations, and where it ends';
END $$;

-- A ban on everyone, with a permission as the exception.
INSERT INTO entity (id, kind, name) OVERRIDING SYSTEM VALUE VALUES (-6, 'activity', 'Using the example records system');
INSERT INTO activity (id) VALUES (-6);
INSERT INTO status (name, kind, description) VALUES
    ('authorised',       'organisation', 'It may use the example records system.'),
    ('example offender', 'organisation', 'It used the system without being authorised.');
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-8, 'must', '(,)', 'assumed', -1, 'Nobody may use the records system unless authorised.');
INSERT INTO obligation (id, positive, activity, breach) VALUES (-8, false, -6, 'example offender');
INSERT INTO condition (obligation, about, kind, status, positive) VALUES
    (-8, 'holder', 'organisation', 'authorised', false);
DO $$
BEGIN
    ASSERT (SELECT bearer = 'everyone' AND demand = 'must not provide: Using the example records system'
                   AND breach = 'example offender'
            FROM obligation_summary WHERE id = -8), 'the summary misreads the ban';
    ASSERT (SELECT condition = 'holder is not authorised' AND power IS NULL AND act IS NULL
            FROM condition_summary WHERE obligation = -8), 'the summary misreads the exception';
    RAISE NOTICE 'ok: a ban on everyone, except those who count as authorised';
END $$;

-- A duty about how a power is used, not whether.
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-9, 'must', '(,)', 'assumed', -1, 'In recommending an administrator, the Minister must consider the advice of the auditor. Invented.');
INSERT INTO obligation (id, role, exercise) VALUES (-9, -2, -2);
DO $$
BEGIN
    ASSERT (SELECT demand = 'when using: establish (any instrument), must (see description)'
            FROM obligation_summary WHERE id = -9), 'the summary misreads a duty about using a power';
    ASSERT NOT EXISTS (SELECT FROM condition_summary k JOIN act a ON a.id = k.act
                       WHERE a.power = -2 AND k.condition LIKE '%advice%'), 'it should not limit the power itself';
    RAISE NOTICE 'ok: a duty about how a power is used';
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
SELECT pg_temp.refuses('a role that must provide an activity',
    $q$INSERT INTO obligation (id, role, activity) VALUES (-7, -2, -4)$q$, '23514');
SELECT pg_temp.refuses('an organisation that must use a power',
    $q$INSERT INTO obligation (id, organisation, power) VALUES (-7, -1, -2)$q$, '23514');
SELECT pg_temp.refuses('everyone having to use one and the same power',
    $q$INSERT INTO obligation (id, power) VALUES (-7, -2)$q$, '23514');
SELECT pg_temp.refuses('an organisation with a duty about using a power',
    $q$INSERT INTO obligation (id, organisation, exercise) VALUES (-7, -1, -2)$q$, '23514');
SELECT pg_temp.refuses('a condition of nothing',
    $q$INSERT INTO condition (about, kind, status) VALUES ('holder', 'organisation', 'authorised')$q$, '23514');
SELECT pg_temp.refuses('one condition of an act and an obligation at once',
    $q$INSERT INTO condition (act, obligation, about, kind, status)
       VALUES (-2, -8, 'holder', 'organisation', 'authorised')$q$, '23514');
-- 23503 foreign key
SELECT pg_temp.refuses('an activity with an object',
    $q$INSERT INTO condition (obligation, about, kind, status)
       VALUES (-8, 'object', 'organisation', 'authorised')$q$, '23503');

ROLLBACK;
