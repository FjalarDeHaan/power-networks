-- flows.sql
-- What moves, from whom to whom, and under what?
-- The other files say who may do what. That is the walls. This one says what
-- happened between them: the flows. Powers move the walls, and flows follow.
-- We keep to the habits of accounting. Every flow leaves one party and arrives
-- at another. Where one is in return for the other there are two flows, linked:
-- money goes to the hospital, and care goes from the hospital to the patient.
-- They need not run along the same path, so whoever pays need not be the one
-- who receives the care.
-- The amount of money per unit of care is a price. An instrument may set one, and
-- what was paid may come to another, so we keep them apart: see "price" and
-- "price_paid".
-- Flows are not claims. Reading a ledger takes no interpretation, so they can be
-- loaded from the files in raw/. Which entity a number in the ledger stands for
-- does take interpretation, so that is a claim: see "listing".

CREATE TABLE unit (
    name        text PRIMARY KEY,
    money       boolean NOT NULL,
    description text NOT NULL,
    UNIQUE (name, money)
);

INSERT INTO unit (name, money, description) VALUES
    ('AUD',  true,  'Australian dollars of the day, not corrected for inflation, without GST.'),
    ('NWAU', false, 'National weighted activity unit. One is a hospital treatment of average cost. '
                    'A treatment that usually costs twice as much counts as two.');

CREATE TABLE flow (
    id         bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    -- From whom to whom? An organisation, or, lumped together, everyone with a
    -- status: all patients. Both empty: we do not know.
    giver      bigint REFERENCES organisation,
    givers     text   REFERENCES status,
    receiver   bigint REFERENCES organisation,
    receivers  text   REFERENCES status,
    activity   bigint REFERENCES activity,       -- what is provided; empty if it is money
    amount     numeric,                          -- empty: not known. Below zero: a correction
    unit       text,
    period     daterange NOT NULL CHECK (NOT isempty(period)),
    technology bigint REFERENCES technology,     -- by means of what; empty if no source says
    -- Under what? Something that was there before the flow and outlasts it: a
    -- contract, an act, an agreement. Whoever can change it can change every
    -- flow under it. Together those flows are an arena, with its own rules.
    -- Empty: only the general rules, the ones that hold for everyone.
    instrument bigint REFERENCES instrument,
    return     bigint REFERENCES flow,           -- the flow that this one is in return for, if any
    source     bigint NOT NULL REFERENCES source,
    locator    text NOT NULL,                    -- where in the source: 'line 8123'
    money      boolean GENERATED ALWAYS AS (activity IS NULL) STORED,
    UNIQUE (id, giver),
    -- Whoever receives this one must have given the other.
    FOREIGN KEY (return, receiver) REFERENCES flow (id, giver),
    -- No care in dollars. Else a hospital that gets twice the money for the same
    -- care would seem to give twice the care.
    FOREIGN KEY (unit, money)      REFERENCES unit (name, money),
    CHECK (num_nonnulls(giver, givers) <= 1),
    CHECK (num_nonnulls(receiver, receivers) <= 1),
    CHECK (giver <> receiver),
    CHECK (return <> id),
    CHECK (num_nonnulls(amount, unit) <> 1)
);
CREATE INDEX ON flow (giver);
CREATE INDEX ON flow (receiver);
CREATE INDEX ON flow (return);

-- Who is who in a ledger. A number can pass from one organisation to another,
-- or an organisation can get a new number, so the claim has dates.
INSERT INTO predicate (name, description) VALUES
    ('listed', 'The ledger means the entity by this number.');

CREATE TABLE listing (
    id        bigint PRIMARY KEY,
    predicate text GENERATED ALWAYS AS ('listed') STORED,
    ledger    text   NOT NULL,                   -- whose numbers these are
    number    text   NOT NULL,
    entity    bigint NOT NULL REFERENCES entity,
    FOREIGN KEY (id, predicate) REFERENCES claim (id, predicate)
);
CREATE INDEX ON listing (ledger, number);

-- A price is set by an instrument: a contract, a tariff, an agreement. It says
-- how much money one unit of care brings in, so it turns care into dollars.
-- That is the advertised price. Its dates are those of the claim.
INSERT INTO predicate (name, description) VALUES
    ('prices', 'The instrument sets the price.');

CREATE TABLE price (
    id         bigint PRIMARY KEY,
    predicate  text GENERATED ALWAYS AS ('prices') STORED,
    instrument bigint  NOT NULL REFERENCES instrument,
    activity   bigint  REFERENCES activity,      -- of what; empty: of all that is counted in this unit
    amount     numeric NOT NULL,
    unit       text    NOT NULL,                 -- of money
    per        text    NOT NULL,                 -- unit of care
    unit_money boolean GENERATED ALWAYS AS (true) STORED,
    per_money  boolean GENERATED ALWAYS AS (false) STORED,
    FOREIGN KEY (id, predicate)    REFERENCES claim (id, predicate),
    FOREIGN KEY (unit, unit_money) REFERENCES unit (name, money),
    FOREIGN KEY (per, per_money)   REFERENCES unit (name, money)
);
CREATE INDEX ON price (instrument);

-- The price paid: what one unit of care actually brought in, all payers
-- together, as far as we know the amounts. It need not equal the advertised
-- price. The gap shows money that moved for some other reason.
CREATE VIEW price_paid AS
SELECT s.id AS flow, sum(m.amount) / s.amount AS amount, m.unit, s.unit AS per
FROM flow s
JOIN flow m ON m.return = s.id AND m.money
WHERE NOT s.money AND s.amount <> 0
GROUP BY s.id, s.amount, m.unit, s.unit;
