-- board.sql
-- Who can replace the board of Austin Health, and who has to move first?
--   psql -d powermap -f questions/board.sql
-- "First" is worked out, not stored: if a power only works on something with a
-- certain status, then whoever can confer that status has to move before it.
-- Not covered: directors whose term simply runs out (at most 3 years, s 65U).

\pset footer off

-- Every power that can empty or fill the board, or end Austin Health itself,
-- with all the moves that must come before it, the first one at the top.
CREATE TEMPORARY VIEW move AS
WITH RECURSIVE target AS (
    SELECT e.id FROM entity e WHERE e.name = 'Austin Health'
    UNION
    SELECT r.id FROM role r JOIN entity e ON e.id = r.organisation
    WHERE e.name IN ('Austin Health', 'Board of Austin Health')
      AND EXISTS (SELECT FROM standing s WHERE s.entity = r.id AND s.status IN ('governing body', 'director'))
),
step AS (
    SELECT DISTINCT r.power AS final, r.power, ARRAY[r.power] AS route,
           w.holder || ' then may: ' || w.acts AS moves
    FROM reach r JOIN target t ON t.id = r.object JOIN power_summary w ON w.id = r.power
    UNION
    SELECT s.final, a.power, a.power || s.route,
           w.holder || ' says: ' || f.status || E'\n' || s.moves
    FROM step s
    JOIN act n           ON n.power = s.power
    JOIN condition c     ON c.act = n.id AND c.positive AND NOT c.discretion
    JOIN conferral f     ON f.status = c.status AND f.positive
    JOIN act a           ON a.id = f.act AND a.power <> ALL (s.route)
    JOIN power_summary w ON w.id = a.power
)
SELECT * FROM step;

-- Only complete routes: nobody can make a further move before the first one.
CREATE TEMPORARY VIEW route AS
SELECT row_number() OVER (ORDER BY final, cardinality(route), route) AS number, route, moves
FROM move m
WHERE NOT EXISTS (SELECT FROM move l
                  WHERE cardinality(l.route) = cardinality(m.route) + 1 AND l.route[2:] = m.route);

\echo
\echo '1. The routes, first move at the top'
SELECT number AS "Route", moves AS "Moves" FROM route ORDER BY number;

\echo
\echo '   On how many of these routes is each of them needed?'
SELECT w.holder AS "Who", count(DISTINCT r.number) AS "Routes", (SELECT count(*) FROM route) AS "Of"
FROM route r CROSS JOIN unnest(r.route) AS p JOIN power_summary w ON w.id = p
GROUP BY w.holder ORDER BY 2 DESC, 1;

\echo
\echo '2. Grounds that a holder judges for themselves'
SELECT p.holder AS "Who", c.status AS "Must be satisfied that it counts as", min(cl.description) AS "For"
FROM (SELECT DISTINCT power FROM move) m
JOIN act a           ON a.power = m.power
JOIN condition c     ON c.act = a.id AND c.discretion
JOIN power_summary p ON p.id = m.power
JOIN claim cl        ON cl.id = m.power
GROUP BY p.holder, m.power, c.status, c.clause ORDER BY m.power, c.clause;

\echo
\echo '3. Duties on the way'
SELECT o.bearer AS "Who", o.description AS "Must"
FROM obligation_summary o JOIN obligation b ON b.id = o.id
WHERE coalesce(b.power, b.exercise) IN (SELECT power FROM move) ORDER BY o.id;

\echo
\echo '4. What it rests on: where to look it up'
SELECT c.ground, count(DISTINCT c.id) AS powers, string_agg(DISTINCT g.locator, ', ') AS "Sections"
FROM (SELECT DISTINCT power FROM move) m
JOIN claim c ON c.id = m.power
LEFT JOIN evidence e ON e.claim = c.id
LEFT JOIN fragment g ON g.id = e.fragment
GROUP BY c.ground;

\echo
\echo '5. Answers that rest on a missing record'
SELECT DISTINCT c.status AS "Assumed not to count as", s.description AS "Meaning"
FROM (SELECT DISTINCT power FROM move) m
JOIN act a       ON a.power = m.power
JOIN condition c ON c.act = a.id AND NOT c.positive
JOIN status s    ON s.name = c.status
WHERE NOT EXISTS (SELECT FROM standing d JOIN entity e ON e.id = d.entity
                  WHERE e.name = 'Austin Health' AND d.status = c.status);
