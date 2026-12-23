-- claims.sql
-- What do we say about the world, since when, and on what grounds?
-- A claim works like an entity: one shared pool here, plus one table per
-- predicate that says what exactly is being claimed.

-- The predicates of the theory. One table each; more come with later files.
CREATE TABLE predicate (
    name        text PRIMARY KEY,
    description text NOT NULL
);

INSERT INTO predicate (name, description) VALUES
    ('exists', 'The entity exists.');

-- How we come to say it. "sourced" means it must rest on at least one fragment.
CREATE TABLE ground (
    name        text PRIMARY KEY,
    sourced     boolean NOT NULL,
    description text NOT NULL
);

INSERT INTO ground (name, sourced, description) VALUES
    ('stated',    true,  'A source says so.'),
    ('inferred',  true,  'No source says so outright, but it follows from what sources say.'),
    ('elicited',  false, 'Someone who knows told us.'),
    ('assumed',   false, 'We suppose it, for want of evidence.'),
    ('synthetic', false, 'Made up on purpose, to explore what would happen.');

CREATE TABLE claim (
    id          bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    predicate   text NOT NULL REFERENCES predicate,
    valid       daterange NOT NULL CHECK (NOT isempty(valid)),  -- when it holds in the world
    ground      text NOT NULL REFERENCES ground,
    run         bigint NOT NULL REFERENCES run,                 -- who made the claim
    description text NOT NULL CHECK (trim(description) <> ''),  -- the claim in our own words
    UNIQUE (id, predicate)
);

COMMENT ON COLUMN claim.valid IS
    'No start: we do not know since when. No end: still so, as far as we know.';

-- What a fragment does for a claim.
CREATE TABLE function (
    name        text PRIMARY KEY,
    description text NOT NULL
);

INSERT INTO function (name, description) VALUES
    ('establishes', 'Brings the thing into being, or ends it.'),
    ('confers',     'Gives a role a power.'),
    ('obliges',     'Says a role must do something, or must not.'),
    ('conditions',  'Says when a power or obligation applies.'),
    ('sanctions',   'Says what may follow if an obligation is breached.'),
    ('appoints',    'Puts someone in a role, or removes them.'),
    ('defines',     'Fixes the meaning of a term the claim relies on.'),
    ('reports',     'Merely tells us that it is so.');

-- The link from what we say to where it is written.
CREATE TABLE evidence (
    claim    bigint NOT NULL REFERENCES claim,
    fragment bigint NOT NULL REFERENCES fragment,
    function text   NOT NULL REFERENCES function,
    PRIMARY KEY (claim, fragment, function)
);

-- A second reading. Always optional.
CREATE TABLE review (
    claim       bigint NOT NULL REFERENCES claim,
    run         bigint NOT NULL REFERENCES run,
    agrees      boolean,                        -- empty: unsure, or agrees only in part
    description text,
    PRIMARY KEY (claim, run)
);

-- The rule that makes the map traceable: a claim on sourced grounds must have
-- evidence. Checked at the end of a transaction, so that a claim and its
-- evidence can be entered one after the other.
CREATE FUNCTION check_evidence() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    subject bigint;
BEGIN
    IF TG_TABLE_NAME = 'claim' THEN
        subject := NEW.id;
    ELSE
        subject := OLD.claim;
    END IF;

    IF EXISTS (SELECT FROM claim c JOIN ground g ON g.name = c.ground
               WHERE c.id = subject AND g.sourced)
       AND NOT EXISTS (SELECT FROM evidence e WHERE e.claim = subject)
    THEN
        RAISE EXCEPTION 'claim % has no evidence', subject
            USING ERRCODE = 'check_violation';
    END IF;
    RETURN NULL;
END $$;

CREATE CONSTRAINT TRIGGER claim_has_evidence
    AFTER INSERT OR UPDATE ON claim
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION check_evidence();

CREATE CONSTRAINT TRIGGER evidence_not_removed
    AFTER UPDATE OR DELETE ON evidence
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION check_evidence();

-- The first predicate, and the simplest: an entity exists.
CREATE TABLE existence (
    id        bigint PRIMARY KEY,
    predicate text GENERATED ALWAYS AS ('exists') STORED,
    entity    bigint NOT NULL REFERENCES entity,
    FOREIGN KEY (id, predicate) REFERENCES claim (id, predicate)
);
