-- Tests for authority.sql, and for conferring powers (powers.sql).
-- psql -v ON_ERROR_STOP=1 -f tests/authority.sql
-- Everything is rolled back. Everything here is invented. Fixture ids are
-- negative so they can never clash with real rows.
BEGIN;

INSERT INTO entity (id, kind, name) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'organisation', 'Example State'),
    (-2, 'role', 'Example Parliament'),
    (-3, 'role', 'Example Secretary'),
    (-4, 'role', 'Example manager'),
    (-5, 'role', 'Example adviser'),
    (-6, 'instrument', 'Example Constitution'),
    (-7, 'instrument', 'Example Act'),
    (-8, 'instrument', 'Example delegation');
INSERT INTO organisation (id) VALUES (-1);
INSERT INTO role (id, organisation) SELECT generate_series(-5, -2), -1;
INSERT INTO instrument (id) SELECT generate_series(-8, -6);
INSERT INTO agent (id, type, name) OVERRIDING SYSTEM VALUE VALUES (-1, 'human', 'Reader One');
INSERT INTO run (id, agent, started, protocol) OVERRIDING SYSTEM VALUE VALUES (-1, -1, now(), 'draft');
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'can', '(,)', 'assumed', -1, 'Parliament may make Acts.'),
    (-2, 'can', '(,)', 'assumed', -1, 'The Secretary may fill any role.'),
    (-3, 'can', '(,)', 'assumed', -1, 'The Secretary may delegate the power to fill roles.'),
    (-4, 'can', '(,)', 'assumed', -1, 'The manager may appoint the adviser.'),
    (-5, 'made_under', '(,)', 'assumed', -1, 'Parliament made the Act.'),
    (-6, 'made_under', '(,)', 'assumed', -1, 'The Secretary made the delegation.'),
    (-7, 'made_under', '(,)', 'assumed', -1, 'Parliament can change the constitution.');
INSERT INTO power (id, role, instrument) VALUES (-1, -2, -6), (-2, -3, -7), (-3, -3, -7), (-4, -4, -8);
INSERT INTO act (id, power, verb, kind, object) OVERRIDING SYSTEM VALUE VALUES
    (-1, -1, 'establish', 'instrument', NULL),
    (-2, -2, 'appoint',   'role',       NULL),
    (-3, -3, 'establish', 'instrument', NULL),
    (-4, -4, 'appoint',   'role',       -5);
INSERT INTO conferral (act, power) VALUES (-3, -2);
INSERT INTO making (id, instrument, power) VALUES (-5, -7, -1), (-6, -8, -3);
SET CONSTRAINTS ALL IMMEDIATE;

DO $$
BEGIN
    ASSERT (SELECT array_agg(instrument ORDER BY instrument) = '{-8,-7,-6}' FROM authority WHERE power = -4),
           'the manager''s power should hang on the delegation, the Act and the constitution';
    RAISE NOTICE 'ok: the chain from a delegated power up to the constitution';
    ASSERT NOT EXISTS (SELECT FROM authority WHERE power = above), 'there should be no loop yet';
    ASSERT NOT EXISTS (SELECT FROM excess), 'the manager stays within what was passed on';
    ASSERT (SELECT count(*) = 1 FROM holding WHERE power = -2), 'the Secretary should keep the power';
    RAISE NOTICE 'ok: a delegate holds a smaller power of their own, and the delegator keeps theirs';
END $$;

INSERT INTO act (id, power, verb, kind) OVERRIDING SYSTEM VALUE VALUES (-5, -4, 'dissolve', 'organisation');
INSERT INTO making (id, instrument, power) VALUES (-7, -6, -1);
DO $$
BEGIN
    ASSERT (SELECT array_agg(act) = '{-5}' FROM excess), 'dissolving organisations was never the Secretary''s to give';
    RAISE NOTICE 'ok: a delegate who can do more than the delegator had to give';
    ASSERT (SELECT array_agg(DISTINCT power) = '{-1}' FROM authority WHERE power = above), 'only parliament can change itself';
    RAISE NOTICE 'ok: a power that can be used to change itself';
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
SELECT pg_temp.refuses('an instrument that confers nothing in particular',
    $q$INSERT INTO conferral (act) VALUES (-1)$q$, '23514');
SELECT pg_temp.refuses('delegating by appointing someone',
    $q$INSERT INTO conferral (act, power) VALUES (-2, -2)$q$, '23503');

ROLLBACK;
