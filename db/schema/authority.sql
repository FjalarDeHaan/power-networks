-- authority.sql
-- What gives an instrument the power to give powers?
-- A power is conferred by an instrument, and the instrument was made by using
-- another power, which was conferred by an instrument, and so on, up to a
-- constitution. Every instituted power hangs in such a chain, and whoever can
-- cut it high up threatens everything below.

INSERT INTO predicate (name, description) VALUES
    ('made_under', 'The instrument was made by using the power.');

CREATE TABLE making (
    id         bigint PRIMARY KEY,
    predicate  text GENERATED ALWAYS AS ('made_under') STORED,
    instrument bigint NOT NULL REFERENCES instrument,
    power      bigint NOT NULL REFERENCES power,
    FOREIGN KEY (id, predicate) REFERENCES claim (id, predicate)
);
CREATE INDEX ON making (instrument);

-- The chain above each power: every instrument and power it depends on. A power
-- that turns up in its own chain is one that can be used to change itself.
CREATE VIEW authority AS
WITH RECURSIVE chain AS (
    SELECT p.id AS power, p.instrument, m.power AS above
    FROM power p LEFT JOIN making m ON m.instrument = p.instrument
    WHERE p.instrument IS NOT NULL
    UNION
    SELECT chain.power, p.instrument, m.power
    FROM chain
    JOIN power p       ON p.id = chain.above AND p.instrument IS NOT NULL
    LEFT JOIN making m ON m.instrument = p.instrument
)
SELECT power, instrument, above FROM chain;

-- Nobody can give what they do not have. This lists acts that go beyond every
-- power that could have been passed on. Shown rather than refused, because it
-- happens: such an act is open to challenge. Only for makers whose powers to
-- delegate we have recorded.
CREATE VIEW excess AS
SELECT DISTINCT c.id AS act, c.power, m.power AS maker
FROM act c
JOIN power w  ON w.id = c.power
JOIN making m ON m.instrument = w.instrument
WHERE EXISTS (SELECT FROM act a JOIN conferral f ON f.act = a.id
              WHERE a.power = m.power AND f.power IS NOT NULL AND f.positive)
  AND NOT EXISTS (
      SELECT FROM act a
      JOIN conferral f ON f.act = a.id AND f.positive
      JOIN act p       ON p.power = f.power
      WHERE a.power = m.power AND p.verb = c.verb AND p.kind = c.kind
        AND (p.object IS NULL OR p.object = c.object)
        AND (p.status IS NULL OR p.status = c.status OR EXISTS (
             SELECT FROM standing s WHERE s.entity = c.object AND s.status = p.status))
        AND (c.own OR NOT p.own OR c.object IS NOT NULL));
