-- doing.sql
-- What do organisations do, and by what means?
-- This is the functional side: not how things are instituted, but how they are
-- done. We record what an organisation is seen to do. What it *could* do is
-- worked out from its people, its technology and its powers.
-- Record it at the lowest level the source gives. Organisations do most things
-- through their parts, and the view below works out the rest.

INSERT INTO predicate (name, description) VALUES
    ('provides', 'The organisation does the activity, by means of the technology if one is given.');

-- A technology is a way of doing something that others could adopt: a device,
-- a protocol, a model of care. A knack is not: it stays with the person who
-- has it. An empty technology means that the source does not name one. If it
-- names several, each is a claim of its own.
CREATE TABLE provision (
    id           bigint PRIMARY KEY,
    predicate    text GENERATED ALWAYS AS ('provides') STORED,
    organisation bigint NOT NULL REFERENCES organisation,
    activity     bigint NOT NULL REFERENCES activity,
    technology   bigint REFERENCES technology,
    FOREIGN KEY (id, predicate) REFERENCES claim (id, predicate)
);

-- What a part does, the whole does, for as long as it is a part. "through" is
-- the part that actually does it, or the organisation itself.
CREATE VIEW provision_overall AS
SELECT p.organisation, p.activity, p.technology, p.organisation AS through, c.valid
FROM provision p JOIN claim c ON c.id = p.id
UNION
SELECT w.whole, p.activity, p.technology, p.organisation, c.valid * w.valid
FROM provision p JOIN claim c ON c.id = p.id
JOIN within w ON w.part = p.organisation AND w.valid && c.valid;
