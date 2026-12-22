-- delegation.sql
-- Whose powers can be passed on, and whose were?
-- A delegated power is a new power, held by someone else, that comes out of an
-- existing one: its parent. It is often smaller, but never larger, since nobody
-- can give what they do not have. The delegator keeps the parent, and can
-- withdraw the instrument that confers the child.
-- Limits of size, "up to 50,000 dollars", stay in the description for now.
-- Two things that are not delegation: someone who signs on behalf of the holder
-- (the act then counts as the holder's own), and an administrator who replaces a
-- board (the power stays in the role, and the role gets a new occupant).

CREATE TABLE delegation (
    power     bigint PRIMARY KEY REFERENCES power,   -- the child
    parent    bigint NOT NULL REFERENCES power,
    CHECK (power <> parent)
);
CREATE INDEX ON delegation (parent);

-- The power to delegate: what an instrument may pass on, if it is established by
-- this act. It never includes the power to delegate itself, unless listed.
CREATE TABLE delegable (
    act   bigint NOT NULL,
    power bigint NOT NULL REFERENCES power,
    verb  text GENERATED ALWAYS AS ('establish') STORED,
    kind  text GENERATED ALWAYS AS ('instrument') STORED,
    PRIMARY KEY (act, power),
    FOREIGN KEY (act, verb, kind) REFERENCES act (id, verb, kind)
);

-- Every act of the child must fall within some act of the parent, and no power
-- descends from itself. Checked at the end of a transaction.
CREATE FUNCTION check_delegation() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    link    delegation;
    subject bigint := CASE TG_OP WHEN 'DELETE' THEN OLD.power ELSE NEW.power END;
BEGIN
    FOR link IN SELECT d.* FROM delegation d
                WHERE CASE TG_TABLE_NAME
                      WHEN 'delegation' THEN d.power = subject
                      ELSE subject IN (d.power, d.parent) END
    LOOP
        IF EXISTS (
            SELECT FROM act c
            WHERE c.power = link.power AND NOT EXISTS (
                SELECT FROM act p
                WHERE p.power = link.parent AND p.verb = c.verb AND p.kind = c.kind
                  AND (p.object IS NULL OR p.object = c.object)
                  AND (p.status IS NULL OR p.status = c.status OR EXISTS (
                       SELECT FROM standing s WHERE s.entity = c.object AND s.status = p.status))
                  AND (c.own OR NOT p.own OR c.object IS NOT NULL)))
        THEN
            RAISE EXCEPTION 'power % goes beyond its parent %', link.power, link.parent
                USING ERRCODE = 'check_violation';
        END IF;
        IF EXISTS (
            WITH RECURSIVE climb AS (
                SELECT link.parent AS power
                UNION
                SELECT d.parent FROM climb JOIN delegation d ON d.power = climb.power
            )
            SELECT FROM climb WHERE power = link.power)
        THEN
            RAISE EXCEPTION 'power % descends from itself', link.power
                USING ERRCODE = 'check_violation';
        END IF;
    END LOOP;
    RETURN NULL;
END $$;

CREATE CONSTRAINT TRIGGER delegation_within_parent
    AFTER INSERT OR UPDATE ON delegation
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION check_delegation();

CREATE CONSTRAINT TRIGGER act_within_parent
    AFTER INSERT OR UPDATE OR DELETE ON act
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION check_delegation();
