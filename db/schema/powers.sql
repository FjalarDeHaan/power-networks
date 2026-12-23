-- powers.sql
-- Who can change what counts, and what gave them the power?
-- This is the institutional side. Three words to keep apart:
--   act       one verb on one object, the smallest change there is
--   power     a bundle of acts that can only be used as a whole, held in a role
--   exercise  one use of a power. Not stored: we record what comes of it.
-- If someone could stop it halfway, it is several powers: a procedure.
-- Still to come: voting rules.

INSERT INTO predicate (name, description) VALUES
    ('can', 'The role holds the power.');

-- Make and break, for things and for the filling of roles. The conjecture is
-- that every institutional change is made of these four.
CREATE TABLE verb (
    name        text PRIMARY KEY,
    description text NOT NULL
);

INSERT INTO verb (name, description) VALUES
    ('establish', 'Makes the thing exist.'),
    ('dissolve',  'Ends its existence.'),
    ('appoint',   'Fills the role.'),
    ('remove',    'Empties the role.');

-- Powers live in roles. A source may name the role itself, "the Minister", or
-- give a rule, "the chief executive of a public health service". A rule is
-- written down once, as the source does, and the view "holding" works out
-- which roles hold the power. "By virtue of" says why: the power lasts only
-- while the role's organisation has that status.
-- Some powers are open to anyone: "a person may apply". People then act in
-- their own right, through their ego role, and "by virtue of" is about them.
CREATE TABLE power (
    id         bigint PRIMARY KEY,
    predicate  text GENERATED ALWAYS AS ('can') STORED,
    role       bigint REFERENCES role,           -- who holds it: this role,
    office     text,                             -- or every role that counts as this;
                                                 -- if both are empty: anyone
    virtue     text,                             -- by virtue of its organisation's status
    instrument bigint REFERENCES instrument,     -- what confers it; empty if nothing does
    office_kind text GENERATED ALWAYS AS ('role') STORED,
    virtue_kind text GENERATED ALWAYS AS ('organisation') STORED,
    FOREIGN KEY (id, predicate)       REFERENCES claim (id, predicate),
    FOREIGN KEY (office, office_kind) REFERENCES status (name, kind),
    FOREIGN KEY (virtue, virtue_kind) REFERENCES status (name, kind),
    CHECK (num_nonnulls(role, office) <= 1)
);

-- What a power does when it is used. An empty object is left open: whoever
-- uses the power decides. We then still know what kind of thing it must be, and
-- a status can narrow it down: "any public health service". "Own" narrows it
-- further, to roles in the same organisation: a board may appoint its own chief
-- executive, not every chief executive.
-- Only organisations, roles and instruments can be instituted. Funding, for
-- instance, establishes an instrument, and the instrument does the rest.
CREATE TABLE act (
    id     bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    power  bigint NOT NULL REFERENCES power,
    verb   text   NOT NULL REFERENCES verb,
    kind   text   NOT NULL,                      -- of the object
    object bigint,                               -- empty: open
    status text,                                 -- limits an open object
    own    boolean NOT NULL DEFAULT false,
    FOREIGN KEY (object, kind) REFERENCES entity (id, kind),
    FOREIGN KEY (status, kind) REFERENCES status (name, kind),
    UNIQUE (power, verb, object),
    CHECK (kind IN ('organisation', 'role', 'instrument')),
    CHECK (kind = 'role' OR verb NOT IN ('appoint', 'remove')),
    CHECK (num_nonnulls(object, status) <= 1),
    CHECK (NOT own OR (kind = 'role' AND object IS NULL)),
    UNIQUE (id, verb, kind),                     -- for conferral, below
    UNIQUE (id, kind)                            -- for conditions
);

-- What an instrument may confer or withdraw, if it is established by this act:
-- a status, or a power. This is how the piece moves, not what comes of it.
-- Whoever can confer a status decides who gets all the powers that are held by
-- virtue of it, and whoever can withdraw it can undo everything that hangs on it.
-- Conferring a power is delegation. It may be the whole of that power or a part
-- of it, and the delegate then holds a power of their own.
CREATE TABLE conferral (
    id       bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    act      bigint NOT NULL,
    status   text   REFERENCES status,
    power    bigint REFERENCES power,
    positive boolean NOT NULL DEFAULT true,      -- false: withdraws it
    own      boolean NOT NULL DEFAULT false,     -- only on the holder's own organisation
    verb     text GENERATED ALWAYS AS ('establish') STORED,
    kind     text GENERATED ALWAYS AS ('instrument') STORED,
    own_kind text GENERATED ALWAYS AS (CASE WHEN own THEN 'organisation' END) STORED,
    FOREIGN KEY (status, own_kind) REFERENCES status (name, kind),
    FOREIGN KEY (act, verb, kind) REFERENCES act (id, verb, kind),
    UNIQUE (act, status),
    UNIQUE (act, power),
    CHECK (num_nonnulls(status, power) = 1),
    CHECK (NOT own OR status IS NOT NULL)
);

-- A power to do nothing is not a power. Checked at the end of a transaction,
-- so that a power and its acts can be entered one after the other.
CREATE FUNCTION check_power() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    subject bigint;
BEGIN
    IF TG_TABLE_NAME = 'power' THEN
        subject := NEW.id;
    ELSE
        subject := OLD.power;
    END IF;

    IF EXISTS (SELECT FROM power WHERE id = subject)
       AND NOT EXISTS (SELECT FROM act WHERE power = subject)
    THEN
        RAISE EXCEPTION 'power % does nothing', subject
            USING ERRCODE = 'check_violation';
    END IF;
    RETURN NULL;
END $$;

CREATE CONSTRAINT TRIGGER power_has_act
    AFTER INSERT ON power
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION check_power();

CREATE CONSTRAINT TRIGGER act_not_removed
    AFTER UPDATE OR DELETE ON act
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION check_power();

-- Which roles hold which powers, and when, once the rules are worked out.
CREATE VIEW holding AS
WITH candidate AS (
    SELECT w.id AS power, w.role, w.virtue, c.valid
    FROM power w JOIN claim c ON c.id = w.id
    WHERE w.role IS NOT NULL
    UNION
    SELECT w.id, s.entity, w.virtue, c.valid * cs.valid
    FROM power w
    JOIN claim c    ON c.id = w.id
    JOIN standing s ON s.status = w.office
    JOIN claim cs   ON cs.id = s.id AND cs.valid && c.valid
    UNION
    SELECT w.id, r.id, w.virtue, c.valid
    FROM power w
    JOIN claim c        ON c.id = w.id
    CROSS JOIN role r
    JOIN organisation g ON g.id = r.organisation AND g.ego
    WHERE num_nonnulls(w.role, w.office) = 0
)
SELECT power, role, valid FROM candidate WHERE virtue IS NULL
UNION
SELECT d.power, d.role, d.valid * cs.valid
FROM candidate d
JOIN role r     ON r.id = d.role
JOIN standing s ON s.entity = r.organisation AND s.status = d.virtue
JOIN claim cs   ON cs.id = s.id AND cs.valid && d.valid;

-- Powers put back together, one per row, for people to read. The computed
-- parts stand next to the description, so that a mismatch is easy to spot.
CREATE VIEW power_summary AS
SELECT w.id,
       coalesce(r.name, 'any ' || w.office, 'anyone') AS holder,
       w.virtue AS by_virtue_of,
       (SELECT string_agg(a.verb || ' ' || coalesce(e.name,
                              CASE WHEN a.own THEN '(own ' ELSE '(any ' END
                              || coalesce(a.status, a.kind) || ')'),
                          ' + ' ORDER BY a.id)
        FROM act a LEFT JOIN entity e ON e.id = a.object WHERE a.power = w.id) AS acts,
       (SELECT string_agg(f.status || CASE WHEN f.own THEN ' (own)' ELSE '' END, ', ' ORDER BY f.status)
        FROM act a JOIN conferral f ON f.act = a.id WHERE a.power = w.id AND f.positive) AS may_confer,
       (SELECT string_agg(f.status || CASE WHEN f.own THEN ' (own)' ELSE '' END, ', ' ORDER BY f.status)
        FROM act a JOIN conferral f ON f.act = a.id WHERE a.power = w.id AND NOT f.positive) AS may_withdraw,
       i.name AS instrument, c.valid, c.ground, c.description
FROM power w
JOIN claim c ON c.id = w.id
LEFT JOIN entity r ON r.id = w.role
LEFT JOIN entity i ON i.id = w.instrument;

-- What each holder can do to what, one entity per row, once the statuses are
-- worked out on both sides. What an act would establish does not exist yet, so
-- it is not listed.
CREATE VIEW reach AS
SELECT h.power, h.role, a.verb, a.object, h.valid
FROM holding h
JOIN act a ON a.power = h.power AND a.object IS NOT NULL
WHERE a.verb <> 'establish'
UNION
SELECT h.power, h.role, a.verb, s.entity, h.valid * cs.valid
FROM holding h
JOIN act a      ON a.power = h.power AND a.verb <> 'establish'
JOIN standing s ON s.status = a.status
JOIN claim cs   ON cs.id = s.id AND cs.valid && h.valid
JOIN role hr    ON hr.id = h.role
LEFT JOIN role o ON o.id = s.entity
WHERE NOT a.own OR o.organisation = hr.organisation;
