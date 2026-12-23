-- obligations.sql
-- What must be done, by whom, and what follows if it is not?
-- An obligation mirrors what it demands, along the two routes of the theory:
--   a role         must use a power
--   an organisation must provide an activity, by means of a technology if one is given
-- "By virtue of" needs no place of its own here, because it is part of the power.
-- Failing it is a breach, and a breach is a status like any other: a finding may
-- confer it, or whoever can punish it may be the judge (see "discretion").
-- A liability is not stored. It is what others can do to you once you are in
-- breach, so it follows from their powers. Where nobody can do anything, the
-- obligation is there all the same, but nobody can enforce it.

INSERT INTO predicate (name, description) VALUES
    ('must', 'The role or organisation has the obligation.');

CREATE TABLE obligation (
    id           bigint PRIMARY KEY,
    predicate    text GENERATED ALWAYS AS ('must') STORED,
    role         bigint REFERENCES role,         -- who bears it: this role,
    office       text,                           -- every role that counts as this,
    organisation bigint REFERENCES organisation, -- this organisation,
    virtue       text,                           -- or, alone, every organisation with this status
    instrument   bigint REFERENCES instrument,   -- what lays it down; empty if nothing does
    positive     boolean NOT NULL DEFAULT true,  -- false: must refrain from it
    power        bigint REFERENCES power,        -- what it demands: use this power,
    activity     bigint REFERENCES activity,     -- or provide this,
    technology   bigint REFERENCES technology,   -- by this means; alone: whatever the activity
                                                 -- if none of the three, see the description
    about        text,                           -- only if this party (as in "condition")
    given        text REFERENCES status,         -- counts as this
    breach       text REFERENCES status,         -- what failing it makes the bearer count as
    office_kind  text GENERATED ALWAYS AS ('role') STORED,
    virtue_kind  text GENERATED ALWAYS AS ('organisation') STORED,
    FOREIGN KEY (id, predicate)       REFERENCES claim (id, predicate),
    FOREIGN KEY (office, office_kind) REFERENCES status (name, kind),
    FOREIGN KEY (virtue, virtue_kind) REFERENCES status (name, kind),
    CHECK (num_nonnulls(role, office, organisation) <= 1),
    CHECK (num_nonnulls(role, office, organisation, virtue) >= 1),
    CHECK (num_nonnulls(power, activity) <= 1),
    CHECK (power IS NULL OR num_nonnulls(role, office) = 1),
    CHECK (activity IS NULL OR num_nonnulls(role, office) = 0),
    CHECK (technology IS NULL OR num_nonnulls(role, office, power) = 0),
    CHECK (about IN ('object', 'occupant', 'host', 'recipient', 'holder')),
    CHECK ((about IS NULL) = (given IS NULL)),
    CHECK (about IS NULL OR about = 'holder' OR power IS NOT NULL)
);

-- Obligations in words.
CREATE VIEW obligation_summary AS
SELECT o.id,
       coalesce(e.name, 'any ' || coalesce(o.office, o.virtue)) AS bearer,
       CASE WHEN num_nonnulls(o.role, o.office, o.organisation) = 1 THEN o.virtue END AS by_virtue_of,
       CASE WHEN o.positive THEN 'must ' ELSE 'must not ' END
       || CASE WHEN o.power IS NOT NULL    THEN 'use: ' || p.acts
               WHEN num_nonnulls(o.activity, o.technology) > 0
               THEN 'provide: ' || coalesce(t.name, '(any activity)') || coalesce(' by means of ' || m.name, '')
               ELSE '(see description)' END AS demand,
       o.about || ' is ' || o.given AS given,
       o.breach, i.name AS instrument, c.valid, c.ground, c.description
FROM obligation o
JOIN claim c ON c.id = o.id
LEFT JOIN entity e ON e.id = coalesce(o.role, o.organisation)
LEFT JOIN entity t ON t.id = o.activity
LEFT JOIN entity m ON m.id = o.technology
LEFT JOIN entity i ON i.id = o.instrument
LEFT JOIN power_summary p ON p.id = o.power;

-- What a breach exposes the bearer to: one row for every power that opens up.
-- "judge" says that the holder of that power decides whether there is a breach.
-- "compelled" is the obligation, if any, to use it. So that obligation can in
-- turn be looked up here, and one can follow how far enforcement goes.
CREATE VIEW liability AS
SELECT o.id AS obligation, x.power, bool_and(x.discretion) AS judge, d.id AS compelled
FROM obligation o
JOIN (SELECT a.power, c.status, c.discretion
      FROM condition c JOIN act a ON a.id = c.act
      WHERE c.positive
      UNION
      SELECT power, status, false FROM act WHERE status IS NOT NULL) x ON x.status = o.breach
LEFT JOIN obligation d ON d.power = x.power AND d.given = o.breach AND d.positive
GROUP BY o.id, x.power, d.id;

-- Obligations that nobody can enforce, as far as we know.
CREATE VIEW unenforced AS
SELECT o.id AS obligation
FROM obligation o
WHERE NOT EXISTS (SELECT FROM liability l WHERE l.obligation = o.id);
