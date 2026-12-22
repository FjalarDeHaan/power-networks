-- Tests for delegation.sql. Everything is rolled back.
-- psql -v ON_ERROR_STOP=1 -f tests/delegation.sql
-- Everything here is invented. Fixture ids are negative so they can never clash.
BEGIN;

INSERT INTO entity (id, kind, name) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'organisation', 'Example Department'),
    (-2, 'role', 'Example Secretary'),
    (-3, 'role', 'Example deputy'),
    (-4, 'role', 'Example manager'),
    (-5, 'role', 'Example adviser');
INSERT INTO organisation (id) VALUES (-1);
INSERT INTO role (id, organisation) SELECT generate_series(-5, -2), -1;
INSERT INTO agent (id, type, name) OVERRIDING SYSTEM VALUE VALUES (-1, 'human', 'Reader One');
INSERT INTO run (id, agent, started, protocol) OVERRIDING SYSTEM VALUE VALUES (-1, -1, now(), 'draft');
INSERT INTO status (name, kind, description) VALUES ('example staff role', 'role', 'A role in the department.');
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE
SELECT id, 'can', '(,)', 'assumed', -1, 'An example power.' FROM generate_series(-6, -1) id;
INSERT INTO power (id, role) VALUES (-1, -2), (-2, -3), (-3, -4), (-4, -2);
INSERT INTO act (id, power, verb, kind, object, status) OVERRIDING SYSTEM VALUE VALUES
    (-1, -1, 'appoint',   'role',       NULL, NULL),    -- the Secretary may fill any role
    (-2, -1, 'remove',    'role',       NULL, NULL),    -- and empty it, in one go
    (-3, -2, 'appoint',   'role',       NULL, 'example staff role'),   -- the deputy, only staff roles
    (-4, -3, 'appoint',   'role',       -5,   NULL),    -- the manager, only the adviser
    (-5, -4, 'establish', 'instrument', NULL, NULL);    -- the Secretary may delegate the first one
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-7, 'counts_as', '(,)', 'assumed', -1, 'The adviser is staff.');
INSERT INTO standing (id, entity, kind, status) VALUES (-7, -5, 'role', 'example staff role');
INSERT INTO delegation (power, parent) VALUES (-2, -1), (-3, -2);
INSERT INTO delegable (act, power) VALUES (-5, -1);
SET CONSTRAINTS ALL IMMEDIATE;

DO $$
BEGIN
    ASSERT (SELECT count(*) = 3 FROM holding WHERE power IN (-1, -2, -3)), 'all three should hold their own power';
    RAISE NOTICE 'ok: a delegate holds a smaller power, and the delegator keeps the parent';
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
SELECT pg_temp.refuses('a delegate who can do more than the delegator',
    $q$INSERT INTO act (power, verb, kind) VALUES (-3, 'dissolve', 'organisation')$q$, '23514');
SELECT pg_temp.refuses('a delegate with a wider reach',
    $q$UPDATE act SET object = NULL WHERE id = -4$q$, '23514');
SELECT pg_temp.refuses('a delegator whose power shrinks below what was passed on',
    $q$UPDATE act SET verb = 'remove' WHERE id = -3$q$, '23514');
SELECT pg_temp.refuses('taking away an act that was passed on',
    $q$DELETE FROM act WHERE id = -1$q$, '23514');
SELECT pg_temp.refuses('a power that descends from itself',
    $q$INSERT INTO delegation (power, parent) VALUES (-1, -3)$q$, '23514');
SELECT pg_temp.refuses('delegating by appointing someone',
    $q$INSERT INTO delegable (act, power) VALUES (-1, -2)$q$, '23503');

ROLLBACK;
