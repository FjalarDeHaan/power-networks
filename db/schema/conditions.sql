-- conditions.sql
-- When may a power be used, and on what? When does an obligation apply?
-- Both are a matter of what somebody or something counts as, or does not:
-- "if unfit", "unless authorised". So both are kept here, in the same way.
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
-- "Is not" holds as long as we have no record that it is. That may just be a gap
-- in our data, so any answer that rests on it has to say so.
-- What a verb needs anyway is not repeated here: one can only dissolve what
-- exists, and only appoint to a role that is empty.

-- The condition is met if every row of at least one clause is met. So rows
-- with the same clause number mean "and", and different numbers mean "or".
CREATE TABLE condition (
    id       bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    act        bigint REFERENCES act,            -- what it is a condition of: this act,
    obligation bigint REFERENCES obligation,     -- or this obligation
    clause   smallint NOT NULL DEFAULT 1,
    about    text     NOT NULL,                  -- which party to the act, see below
    kind     text     NOT NULL,                  -- of that party
    status   text     NOT NULL,                  -- if it counts as this
    positive boolean  NOT NULL DEFAULT true,     -- false: if it does not
    joint    boolean  NOT NULL DEFAULT false,    -- one instrument must say it of all
    discretion boolean NOT NULL DEFAULT false,   -- the holder decides whether it is met
    confers  text,                               -- which conferral, if about a recipient
    -- object: what the act is done to. occupant: who is appointed or removed.
    -- host: the organisation of that role.
    -- recipient: what gets or loses a status through the instrument being established.
    -- holder: the organisation of the role that uses the power, or bears the
    -- obligation. It is the only party there is when the obligation is to provide
    -- an activity. With a power, the parties are those of the power.
    party    text GENERATED ALWAYS AS (CASE about WHEN 'object'    THEN kind
                                                  WHEN 'occupant'  THEN 'role'
                                                  WHEN 'host'      THEN 'role'
                                                  WHEN 'recipient' THEN 'instrument' END) STORED,
    demand   text GENERATED ALWAYS AS (CASE WHEN about <> 'holder' THEN 'power' END) STORED,
    FOREIGN KEY (act, party)    REFERENCES act (id, kind),
    FOREIGN KEY (obligation, demand) REFERENCES obligation (id, demand),
    FOREIGN KEY (act, confers)  REFERENCES conferral (act, status),
    FOREIGN KEY (status, kind)  REFERENCES status (name, kind),
    FOREIGN KEY (confers, kind) REFERENCES status (name, kind),
    UNIQUE NULLS NOT DISTINCT (act, obligation, clause, about, status, confers),
    CHECK (num_nonnulls(act, obligation) = 1),
    CHECK (about IN ('object', 'occupant', 'host', 'recipient', 'holder')),
    CHECK ((about = 'recipient') = (confers IS NOT NULL)),
    CHECK (about <> 'occupant' OR kind IN ('person', 'organisation')),
    CHECK (about NOT IN ('holder', 'host') OR kind = 'organisation'),
    CHECK (positive OR NOT joint),
    CHECK (act IS NOT NULL OR NOT joint),
    CHECK (NOT (joint AND discretion))
);

COMMENT ON COLUMN condition.joint IS
    'Within one use of a power, all joint conditions must be met through one and the same instrument. '
    'Else a recommendation to merge A with B and one to merge C with D would allow merging A with C.';

-- Conditions in words, one row per act or obligation, to read next to
-- power_summary and obligation_summary.
CREATE VIEW condition_summary AS
SELECT power, act, obligation, string_agg(clause, ' OR ' ORDER BY number) AS condition
FROM (SELECT a.power, c.act, c.obligation, c.clause AS number,
             string_agg(coalesce(c.confers || ' ', '') || c.about
                        || CASE WHEN c.positive THEN ' is ' ELSE ' is not ' END || c.status
                        || CASE WHEN c.joint THEN ' (jointly)' ELSE '' END
                        || CASE WHEN c.discretion THEN ' (in the holder''s view)' ELSE '' END,
                        ' AND ' ORDER BY c.id) AS clause
      FROM condition c LEFT JOIN act a ON a.id = c.act
      GROUP BY a.power, c.act, c.obligation, c.clause) x
GROUP BY power, act, obligation;
