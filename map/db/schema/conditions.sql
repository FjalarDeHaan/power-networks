-- conditions.sql
-- When may a power be used, and on what?
-- Most limits in an act of parliament are somebody else's say: "on the
-- recommendation of the Minister", "with the approval of the Secretary". Saying
-- so changes what the thing in question counts as. A recommendation is an
-- instrument that confers the status "recommended", and the next power in the
-- procedure works only on what has that status. A veto is not saying it.
-- "If the Minister is satisfied that" is different, because there the holder
-- of the power is the judge. We assume that it stops nobody, but that a court
-- may look at it when asked to undo the result. Such a condition is marked as
-- a discretion: it counts as met, and leaves the result open to challenge.
-- A condition on the holder suspends a power without taking it away: directors
-- of a company in voluntary administration still hold their powers, but cannot
-- use them until it ends. Compare "virtue" of a power, which says why it is held.
-- What a verb needs anyway is not repeated here: one can only dissolve what
-- exists, and only appoint to a role that is empty.

-- The condition is met if every row of at least one clause is met. So rows
-- with the same clause number mean "and", and different numbers mean "or".
CREATE TABLE condition (
    id       bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    act      bigint   NOT NULL REFERENCES act,
    clause   smallint NOT NULL DEFAULT 1,
    about    text     NOT NULL,                  -- which party to the act, see below
    kind     text     NOT NULL,                  -- of that party
    status   text     NOT NULL,                  -- what it must count as
    positive boolean  NOT NULL DEFAULT true,     -- false: must not count as
    joint    boolean  NOT NULL DEFAULT false,    -- one instrument must say it of all
    discretion boolean NOT NULL DEFAULT false,   -- the holder decides whether it is met
    confers  text,                               -- which conferral, if about a recipient
    -- object: what the act is done to. occupant: who is appointed or removed.
    -- host: the organisation of that role.
    -- recipient: what gets or loses a status through the instrument being established.
    -- holder: the organisation of the role that uses the power.
    party    text GENERATED ALWAYS AS (CASE about WHEN 'object'    THEN kind
                                                  WHEN 'occupant'  THEN 'role'
                                                  WHEN 'host'      THEN 'role'
                                                  WHEN 'recipient' THEN 'instrument' END) STORED,
    FOREIGN KEY (act, party)    REFERENCES act (id, kind),
    FOREIGN KEY (act, confers)  REFERENCES conferral (act, status),
    FOREIGN KEY (status, kind)  REFERENCES status (name, kind),
    FOREIGN KEY (confers, kind) REFERENCES status (name, kind),
    UNIQUE NULLS NOT DISTINCT (act, clause, about, status, confers),
    CHECK (about IN ('object', 'occupant', 'host', 'recipient', 'holder')),
    CHECK ((about = 'recipient') = (confers IS NOT NULL)),
    CHECK (about <> 'occupant' OR kind IN ('person', 'organisation')),
    CHECK (about NOT IN ('holder', 'host') OR kind = 'organisation'),
    CHECK (positive OR NOT joint),
    CHECK (NOT (joint AND discretion))
);

COMMENT ON COLUMN condition.joint IS
    'Within one use of a power, all joint conditions must be met through one and the same instrument. '
    'Else a recommendation to merge A with B and one to merge C with D would allow merging A with C.';

-- Conditions in words, one row per act, to read next to power_summary.
CREATE VIEW condition_summary AS
SELECT power, act, string_agg(clause, ' OR ' ORDER BY number) AS condition
FROM (SELECT a.power, a.id AS act, c.clause AS number,
             string_agg(coalesce(c.confers || ' ', '') || c.about
                        || CASE WHEN c.positive THEN ' is ' ELSE ' is not ' END || c.status
                        || CASE WHEN c.joint THEN ' (jointly)' ELSE '' END
                        || CASE WHEN c.discretion THEN ' (in the holder''s view)' ELSE '' END,
                        ' AND ' ORDER BY c.id) AS clause
      FROM condition c JOIN act a ON a.id = c.act
      GROUP BY a.power, a.id, c.clause) x
GROUP BY power, act;
