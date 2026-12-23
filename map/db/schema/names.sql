-- names.sql
-- What is it officially called, and since when?
-- "name" in the table entity is only our own label. An official name is a claim
-- like any other: somebody gave it, by some instrument, from some date.
-- Changing it gives nobody a power, but it matters for knowing what is what. A
-- renamed organisation is still the same one, with two names one after the
-- other. A merged organisation is a new one.

INSERT INTO predicate (name, description) VALUES
    ('named', 'The entity officially has the name.');

CREATE TABLE naming (
    id         bigint PRIMARY KEY,
    predicate  text GENERATED ALWAYS AS ('named') STORED,
    entity     bigint NOT NULL REFERENCES entity,
    name       text   NOT NULL CHECK (trim(name) <> ''),
    instrument bigint REFERENCES instrument,     -- what gave it; empty if we do not know
    FOREIGN KEY (id, predicate) REFERENCES claim (id, predicate)
);
CREATE INDEX ON naming (entity);
CREATE INDEX ON naming (name);
