-- occupancy.sql
-- Who holds which role, and when?
-- A role is a slot for one occupant. A board with nine directors has nine slots.
-- Where the sources do not tell slots apart, their numbers are our own labels.
-- Never read succession into them: a new director in slot 4 need not have
-- replaced the previous director in slot 4.

INSERT INTO predicate (name, description) VALUES
    ('occupies', 'The person or organisation holds the role.'),
    ('vacant',   'Nobody holds the role.');

-- The occupant is a person, or an organisation that holds a role in another
-- one, such as a member of a consortium. It then acts through its own roles,
-- so the chain still ends in persons.
-- No claim about a role means that we do not know who holds it. If we know
-- that nobody does, that is a claim of its own: see vacancy.
CREATE TABLE occupancy (
    id           bigint PRIMARY KEY,
    predicate    text GENERATED ALWAYS AS ('occupies') STORED,
    role         bigint NOT NULL REFERENCES role,
    person       bigint REFERENCES person,
    organisation bigint REFERENCES organisation,
    FOREIGN KEY (id, predicate) REFERENCES claim (id, predicate),
    CHECK (num_nonnulls(person, organisation) = 1)
);

-- A role known to be empty. Nobody can use its powers until it is filled.
CREATE TABLE vacancy (
    id        bigint PRIMARY KEY,
    predicate text GENERATED ALWAYS AS ('vacant') STORED,
    role      bigint NOT NULL REFERENCES role,
    FOREIGN KEY (id, predicate) REFERENCES claim (id, predicate)
);

-- Claims that cannot both be true: two occupants in one slot at the same time,
-- or a slot both filled and vacant. Shown rather than refused, because sources
-- do contradict each other.
CREATE VIEW clash AS
WITH holding AS (
    SELECT o.id, o.role, coalesce(o.person, o.organisation) AS occupant, c.valid
    FROM occupancy o JOIN claim c ON c.id = o.id
    UNION ALL
    SELECT v.id, v.role, NULL, c.valid
    FROM vacancy v JOIN claim c ON c.id = v.id
)
SELECT a.role, a.id AS claim, b.id AS other, a.valid * b.valid AS valid
FROM holding a
JOIN holding b ON b.role = a.role AND b.id > a.id
              AND b.occupant IS DISTINCT FROM a.occupant
              AND b.valid && a.valid;
