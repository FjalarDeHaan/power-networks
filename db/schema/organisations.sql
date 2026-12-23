-- organisations.sql
-- Which organisation is part of which?
-- An emergency department is part of a hospital, and a board is part of the
-- organisation it governs. An organisation can be part of several others, so
-- this is not a tree. We record one where a source recognises it: an
-- instrument, or at least an org chart.
-- Being part of an organisation is not the same as holding a role in it. That
-- is an occupancy, and there loops are possible: two companies can sit on
-- each other's boards.

INSERT INTO predicate (name, description) VALUES
    ('part_of', 'The organisation is part of the other one.');

CREATE TABLE nesting (
    id        bigint PRIMARY KEY,
    predicate text GENERATED ALWAYS AS ('part_of') STORED,
    part      bigint NOT NULL REFERENCES organisation,
    whole     bigint NOT NULL REFERENCES organisation,
    FOREIGN KEY (id, predicate) REFERENCES claim (id, predicate)
);
CREATE INDEX ON nesting (part);

-- Everything an organisation is part of, at any depth, and when. A chain
-- holds only while all of its links do.
CREATE VIEW within AS
WITH RECURSIVE chain AS (
    SELECT n.part, n.whole, c.valid
    FROM nesting n JOIN claim c ON c.id = n.id
    UNION
    SELECT chain.part, n.whole, chain.valid * c.valid
    FROM chain
    JOIN nesting n ON n.part = chain.whole
    JOIN claim c   ON c.id = n.id AND c.valid && chain.valid
)
SELECT part, whole, valid FROM chain;

-- Two rules. Nothing is part of itself, directly or through others, at any one
-- time. And an ego-org is where the nesting stops: it has no parts, and it is
-- not a part. People join organisations by holding roles.
CREATE FUNCTION check_nesting() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    link nesting;
BEGIN
    SELECT * INTO link FROM nesting WHERE id = NEW.id;
    IF NOT FOUND THEN
        RETURN NULL;    -- some other sort of claim, or a link since removed
    END IF;

    IF EXISTS (SELECT FROM organisation
               WHERE id IN (link.part, link.whole) AND ego)
    THEN
        RAISE EXCEPTION 'claim % nests an ego-org', link.id
            USING ERRCODE = 'check_violation';
    END IF;

    -- Climb from this link and see whether we come back to where we started.
    IF EXISTS (
        WITH RECURSIVE climb AS (
            SELECT link.whole AS whole, c.valid
            FROM claim c WHERE c.id = link.id
            UNION
            SELECT n.whole, climb.valid * c.valid
            FROM climb
            JOIN nesting n ON n.part = climb.whole
            JOIN claim c   ON c.id = n.id AND c.valid && climb.valid
        )
        SELECT FROM climb WHERE whole = link.part)
    THEN
        RAISE EXCEPTION 'claim % makes organisation % part of itself', link.id, link.part
            USING ERRCODE = 'check_violation';
    END IF;
    RETURN NULL;
END $$;

CREATE CONSTRAINT TRIGGER nesting_is_sound
    AFTER INSERT OR UPDATE ON nesting
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION check_nesting();

-- Changing the dates of a claim can close a loop too.
CREATE CONSTRAINT TRIGGER nesting_stays_sound
    AFTER UPDATE ON claim
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW WHEN (NEW.predicate = 'part_of')
    EXECUTE FUNCTION check_nesting();
