-- Tests for flows.sql. Everything is rolled back.
-- psql -v ON_ERROR_STOP=1 -f tests/flows.sql
-- Everything here is invented. Ids are negative so they never clash with real rows.
BEGIN;

INSERT INTO entity (id, kind, name) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'organisation', 'State'), (-2, 'organisation', 'East Health'), (-3, 'organisation', 'Insurer'),
    (-4, 'activity', 'Acute care'), (-5, 'instrument', 'Funding agreement'), (-6, 'technology', 'Pool account');
INSERT INTO organisation (id) VALUES (-1), (-2), (-3);
INSERT INTO activity (id) VALUES (-4);
INSERT INTO instrument (id) VALUES (-5);
INSERT INTO technology (id) VALUES (-6);
INSERT INTO status (name, kind, description) VALUES ('test patient', 'person', 'Invented.');
INSERT INTO source (id, title, retrieved, hash) OVERRIDING SYSTEM VALUE VALUES (-1, 'Ledger', now(), repeat('f', 64));
INSERT INTO agent (id, type, name) OVERRIDING SYSTEM VALUE VALUES (-1, 'human', 'Reader One');
INSERT INTO run (id, agent, started, protocol) OVERRIDING SYSTEM VALUE VALUES (-1, -1, now(), 'draft');
INSERT INTO claim (id, predicate, valid, ground, run, description) OVERRIDING SYSTEM VALUE VALUES
    (-1, 'listed', '[2020-01-01,)', 'assumed', -1, 'In the ledger, 42 is East Health.'),
    (-2, 'exists', '(,)',           'assumed', -1, 'For the refusals below.'),
    (-3, 'prices', '[2025-07-01,2026-07-01)', 'assumed', -1, 'The agreement sets a price of 7000 dollars.'),
    (-4, 'prices', '(,)',           'assumed', -1, 'For the refusals below.');
INSERT INTO price (id, instrument, amount, unit, per) VALUES (-3, -5, 7000, 'AUD', 'NWAU');
INSERT INTO listing (id, ledger, number, entity) VALUES (-1, 'Test ledger', '42', -2);

-- Two payers for the same care, and a sale at the hospital's cafe.
INSERT INTO flow (id, giver, receivers, activity, amount, unit, period, source, locator) OVERRIDING SYSTEM VALUE VALUES
    (-10, -2, 'test patient', -4, 100, 'NWAU', '[2025-07-01,2025-08-01)', -1, 'line 1'),
    (-11, -2, 'test patient', -4, NULL, NULL,  '[2025-08-01,2025-09-01)', -1, 'line 2');
INSERT INTO flow (giver, receiver, amount, unit, period, technology, instrument, return, source, locator) VALUES
    (-1, -2, 600000, 'AUD', '[2025-07-01,2025-08-01)', -6, -5, -10, -1, 'line 1'),
    (-3, -2, 150000, 'AUD', '[2025-07-01,2025-08-01)', NULL, NULL, -10, -1, 'line 1'),
    (-1, -2, 700000, 'AUD', '[2025-08-01,2025-09-01)', -6, -5, -11, -1, 'line 2'),
    (-1, -2, -20000, 'AUD', '[2025-08-01,2025-09-01)', -6, -5, -11, -1, 'line 3');
INSERT INTO flow (givers, receiver, amount, unit, period, source, locator) VALUES
    ('test patient', -2, 5, 'AUD', '[2025-08-03,2025-08-04)', -1, 'line 4');
SET CONSTRAINTS ALL IMMEDIATE;

DO $$
BEGIN
    ASSERT (SELECT amount = 7500 AND unit = 'AUD' AND per = 'NWAU' FROM price_paid WHERE flow = -10), 'two payers should add up to one price';
    RAISE NOTICE 'ok: the price paid adds up all payers';
    ASSERT (SELECT q.amount - p.amount = 500 FROM price_paid q, price p WHERE q.flow = -10 AND p.id = -3), 'paid and advertised should be able to differ';
    RAISE NOTICE 'ok: the price paid may differ from the advertised one';
    ASSERT NOT EXISTS (SELECT FROM price_paid WHERE flow = -11), 'no amount of care, no price';
    RAISE NOTICE 'ok: without an amount of care there is no price';
    ASSERT (SELECT sum(amount) = 680000 FROM flow WHERE return = -11), 'a correction should count';
    RAISE NOTICE 'ok: a correction lowers what was paid';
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

-- 23502 not null, 23503 foreign key, 23514 check
SELECT pg_temp.refuses('care in dollars',
    $q$INSERT INTO flow (giver, activity, amount, unit, period, source, locator) VALUES (-2, -4, 1, 'AUD', '[2025-07-01,2025-08-01)', -1, 'x')$q$, '23503');
SELECT pg_temp.refuses('money in units of care',
    $q$INSERT INTO flow (giver, amount, unit, period, source, locator) VALUES (-1, 1, 'NWAU', '[2025-07-01,2025-08-01)', -1, 'x')$q$, '23503');
SELECT pg_temp.refuses('an amount without a unit',
    $q$INSERT INTO flow (giver, amount, period, source, locator) VALUES (-1, 1, '[2025-07-01,2025-08-01)', -1, 'x')$q$, '23514');
SELECT pg_temp.refuses('paying one organisation for the care of another',
    $q$INSERT INTO flow (giver, receiver, amount, unit, period, return, source, locator) VALUES (-1, -3, 1, 'AUD', '[2025-07-01,2025-08-01)', -10, -1, 'x')$q$, '23503');
SELECT pg_temp.refuses('a return for a flow that is not there',
    $q$INSERT INTO flow (giver, amount, unit, period, return, source, locator) VALUES (-1, 1, 'AUD', '[2025-07-01,2025-08-01)', -99, -1, 'x')$q$, '23503');
SELECT pg_temp.refuses('a flow from an organisation to itself',
    $q$INSERT INTO flow (giver, receiver, amount, unit, period, source, locator) VALUES (-1, -1, 1, 'AUD', '[2025-07-01,2025-08-01)', -1, 'x')$q$, '23514');
SELECT pg_temp.refuses('a bank account that receives money',
    $q$INSERT INTO flow (giver, receiver, amount, unit, period, source, locator) VALUES (-1, -6, 1, 'AUD', '[2025-07-01,2025-08-01)', -1, 'x')$q$, '23503');
SELECT pg_temp.refuses('a flow without a source',
    $q$INSERT INTO flow (giver, amount, unit, period, locator) VALUES (-1, 1, 'AUD', '[2025-07-01,2025-08-01)', 'x')$q$, '23502');
SELECT pg_temp.refuses('a price in units of care',
    $q$INSERT INTO price (id, instrument, amount, unit, per) VALUES (-4, -5, 1, 'NWAU', 'NWAU')$q$, '23503');
SELECT pg_temp.refuses('a price per dollar',
    $q$INSERT INTO price (id, instrument, amount, unit, per) VALUES (-4, -5, 1, 'AUD', 'AUD')$q$, '23503');
SELECT pg_temp.refuses('a price that no instrument sets',
    $q$INSERT INTO price (id, amount, unit, per) VALUES (-4, 1, 'AUD', 'NWAU')$q$, '23502');
SELECT pg_temp.refuses('a ledger number that hangs on another sort of claim',
    $q$INSERT INTO listing (id, ledger, number, entity) VALUES (-2, 'Test ledger', '43', -2)$q$, '23503');

ROLLBACK;
