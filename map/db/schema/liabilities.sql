-- liabilities.sql
-- What follows if an obligation is not met?
-- Failing it is a breach, and a breach is a status like any other: a finding may
-- confer it, or whoever can punish it may be the judge (see "discretion").
-- A liability is not stored. It is what others can do to you once you are in
-- breach, so it follows from their powers. Where nobody can do anything, the
-- obligation is there all the same, but nobody can enforce it.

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
LEFT JOIN obligation d ON d.power = x.power AND d.positive
      AND EXISTS (SELECT FROM condition c
                  WHERE c.obligation = d.id AND c.status = o.breach AND c.positive)
GROUP BY o.id, x.power, d.id;

-- Obligations that nobody can enforce, as far as we know.
CREATE VIEW unenforced AS
SELECT o.id AS obligation
FROM obligation o
WHERE NOT EXISTS (SELECT FROM liability l WHERE l.obligation = o.id);
