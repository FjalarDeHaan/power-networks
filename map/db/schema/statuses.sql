-- statuses.sql
-- What does an entity count as?
-- "Public health service" is not a description but a status: a hospital is one
-- because an instrument says so, and being one changes what others can do to
-- it. In Searle's words, X counts as Y in context C. Whoever can confer a
-- status can therefore shift a whole set of powers at once.

INSERT INTO predicate (name, description) VALUES
    ('counts_as', 'The entity has the status.');

-- Only statuses that some rule relies on. Mere descriptions, such as "large"
-- or "regional", do not belong here.
CREATE TABLE status (
    name        text PRIMARY KEY,
    kind        text NOT NULL REFERENCES kind,   -- what can have it
    description text NOT NULL,
    UNIQUE (name, kind)
);

CREATE TABLE standing (
    id         bigint PRIMARY KEY,
    predicate  text GENERATED ALWAYS AS ('counts_as') STORED,
    entity     bigint NOT NULL,
    kind       text   NOT NULL,
    status     text   NOT NULL,
    instrument bigint REFERENCES instrument,     -- what confers it; empty if nothing does
    FOREIGN KEY (id, predicate) REFERENCES claim (id, predicate),
    FOREIGN KEY (entity, kind)  REFERENCES entity (id, kind),
    FOREIGN KEY (status, kind)  REFERENCES status (name, kind)
);
CREATE INDEX ON standing (status);
