-- obligations.sql
-- What must be done, or must not, and by whom?
-- An obligation says "must" about one of the two kinds of work:
--   institutional   a role must use a power
--   functional      an organisation must provide an activity
-- Using a technology is an activity too: "must not use the records system".
-- Some obligations are about how a power is used, not whether: "in deciding, the
-- Secretary must consider". The power works without it, but whoever can undo
-- the result has a reason to. What must be considered stays in the description.
-- When an obligation applies is said in "condition", as it is for powers. So a
-- permission is not recorded as such. "Staff may use the system" means that a
-- ban on using it does not apply to whoever counts as authorised.

INSERT INTO predicate (name, description) VALUES
    ('must', 'The role or organisation has the obligation.');

CREATE TABLE obligation (
    id           bigint PRIMARY KEY,
    predicate    text GENERATED ALWAYS AS ('must') STORED,
    -- Who bears it? If all four are empty: everyone.
    role         bigint REFERENCES role,         -- this role,
    office       text,                           -- every role that counts as this,
    organisation bigint REFERENCES organisation, -- this organisation,
    virtue       text,                           -- or, alone, every organisation with this status
    positive     boolean NOT NULL DEFAULT true,  -- false: must not
    exercise     bigint REFERENCES power,        -- whenever using this power, if given
    power        bigint REFERENCES power,        -- use this power,
    activity     bigint REFERENCES activity,     -- or provide this; if neither, see the description
    breach       text REFERENCES status,         -- what failing it makes the bearer count as
    instrument   bigint REFERENCES instrument,   -- what lays it down; empty if nothing does
    office_kind  text GENERATED ALWAYS AS ('role') STORED,
    virtue_kind  text GENERATED ALWAYS AS ('organisation') STORED,
    demand       text GENERATED ALWAYS AS (CASE WHEN power IS NOT NULL    THEN 'power'
                                                WHEN activity IS NOT NULL THEN 'activity' END) STORED,
    FOREIGN KEY (id, predicate)       REFERENCES claim (id, predicate),
    FOREIGN KEY (office, office_kind) REFERENCES status (name, kind),
    FOREIGN KEY (virtue, virtue_kind) REFERENCES status (name, kind),
    UNIQUE (id, demand),                         -- for conditions
    CHECK (num_nonnulls(role, office, organisation) <= 1),
    CHECK (num_nonnulls(power, activity) <= 1),
    CHECK (power IS NULL OR num_nonnulls(role, office) = 1),
    CHECK (exercise IS NULL OR num_nonnulls(role, office) = 1),
    CHECK (activity IS NULL OR num_nonnulls(role, office) = 0)
);

-- Obligations in words. When they apply is in condition_summary.
CREATE VIEW obligation_summary AS
SELECT o.id,
       coalesce(e.name, 'any ' || coalesce(o.office, o.virtue), 'everyone') AS bearer,
       CASE WHEN num_nonnulls(o.role, o.office, o.organisation) = 1 THEN o.virtue END AS by_virtue_of,
       coalesce('when using: ' || x.acts || ', ', '')
       || CASE WHEN o.positive THEN 'must ' ELSE 'must not ' END
       || CASE WHEN o.power IS NOT NULL    THEN 'use: ' || p.acts
               WHEN o.activity IS NOT NULL THEN 'provide: ' || t.name
               ELSE '(see description)' END AS demand,
       o.breach, i.name AS instrument, c.valid, c.ground, c.description
FROM obligation o
JOIN claim c ON c.id = o.id
LEFT JOIN entity e ON e.id = coalesce(o.role, o.organisation)
LEFT JOIN entity t ON t.id = o.activity
LEFT JOIN entity i ON i.id = o.instrument
LEFT JOIN power_summary p ON p.id = o.power
LEFT JOIN power_summary x ON x.id = o.exercise;
