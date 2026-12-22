-- powers.sql
-- Who can change what counts, and what gave them the power?
-- This is the institutional side. Three words to keep apart:
--   act       one verb on one object, the smallest change there is
--   power     a bundle of acts that can only be used as a whole, held in a role
--   exercise  one use of a power. Not stored: we record what comes of it.
-- If someone could stop it halfway, it is several powers: a procedure.
-- Still to come: conditions, limits on what is left open, and voting rules.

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

CREATE TABLE power (
    id         bigint PRIMARY KEY,
    predicate  text GENERATED ALWAYS AS ('can') STORED,
    role       bigint NOT NULL REFERENCES role,  -- who holds it
    instrument bigint REFERENCES instrument,     -- what confers it; empty if nothing does
    FOREIGN KEY (id, predicate) REFERENCES claim (id, predicate)
);

-- What a power does when it is used. An empty object is left open: whoever
-- uses the power decides. We then still know what kind of thing it must be.
-- Only organisations, roles and instruments can be instituted. Funding, for
-- instance, establishes an instrument, and the instrument does the rest.
CREATE TABLE act (
    id     bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    power  bigint NOT NULL REFERENCES power,
    verb   text   NOT NULL REFERENCES verb,
    kind   text   NOT NULL,                      -- of the object
    object bigint,                               -- empty: open
    FOREIGN KEY (object, kind) REFERENCES entity (id, kind),
    UNIQUE (power, verb, object),
    CHECK (kind IN ('organisation', 'role', 'instrument')),
    CHECK (kind = 'role' OR verb NOT IN ('appoint', 'remove'))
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

-- Powers put back together, one per row, for people to read. The computed
-- acts stand next to the description, so that a mismatch is easy to spot.
CREATE VIEW power_summary AS
SELECT w.id, r.name AS role,
       (SELECT string_agg(a.verb || ' ' || coalesce(e.name, '(any ' || a.kind || ')'),
                          ' + ' ORDER BY a.id)
        FROM act a LEFT JOIN entity e ON e.id = a.object WHERE a.power = w.id) AS acts,
       i.name AS instrument, c.valid, c.ground, c.description
FROM power w
JOIN claim  c ON c.id = w.id
JOIN entity r ON r.id = w.role
LEFT JOIN entity i ON i.id = w.instrument;
