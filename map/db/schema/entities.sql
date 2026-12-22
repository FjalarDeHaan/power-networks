-- entities.sql
-- What things are there? Identity only: no dates, no powers, no sources yet.
-- A row here means "this is something we talk about". Everything we *claim*
-- about it (that it exists, since when, who holds it) lives in the other files.

-- The six kinds, each with the test that decides membership.
CREATE TABLE kind (
    name        text PRIMARY KEY,
    description text NOT NULL
);

INSERT INTO kind (name, description) VALUES
    ('person',       'Can act. Every chain of acting ends in persons.'),
    ('organisation', 'Has roles of its own, and does what no member does alone. Can itself hold roles in other organisations.'),
    ('role',         'Can be occupied. Powers are held here.'),
    ('instrument',   'Changes what someone may or must do. The durable result of an act.'),
    ('activity',     'The doing itself: what instruments are ultimately about.'),
    ('technology',   'Changes what someone can do. A way of doing something, in the broad sense.');

-- One pool of identities, so that anything can refer to anything.
CREATE TABLE entity (
    id          bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    kind        text NOT NULL REFERENCES kind,
    name        text NOT NULL,   -- our label, not a claim about the official name
    description text,
    UNIQUE (id, kind)            -- lets the tables below insist on the right kind
);

-- One table per kind. "id" is the entity's id: the same number in both tables.
-- Read together they are one table split in two: entity holds what every kind
-- shares, and the kind's own table holds what only that kind has.
-- The generated column plus the two-column foreign key make it impossible to
-- file an organisation as a person, and so on.
--   SELECT id, name FROM organisation JOIN entity USING (id);
CREATE TABLE person (
    id   bigint PRIMARY KEY,
    kind text GENERATED ALWAYS AS ('person') STORED,
    FOREIGN KEY (id, kind) REFERENCES entity (id, kind)
);

-- The smallest organisation is one person with their own powers: the ego-org.
-- It has one role, the ego role, which that person occupies like any other.
-- Unlike a practice, it cannot be handed over. That is why it is marked.
CREATE TABLE organisation (
    id   bigint PRIMARY KEY,
    kind text GENERATED ALWAYS AS ('organisation') STORED,
    ego  boolean NOT NULL DEFAULT false,
    FOREIGN KEY (id, kind) REFERENCES entity (id, kind)
);

CREATE TABLE instrument (
    id   bigint PRIMARY KEY,
    kind text GENERATED ALWAYS AS ('instrument') STORED,
    FOREIGN KEY (id, kind) REFERENCES entity (id, kind)
);

CREATE TABLE activity (
    id   bigint PRIMARY KEY,
    kind text GENERATED ALWAYS AS ('activity') STORED,
    FOREIGN KEY (id, kind) REFERENCES entity (id, kind)
);

CREATE TABLE technology (
    id   bigint PRIMARY KEY,
    kind text GENERATED ALWAYS AS ('technology') STORED,
    FOREIGN KEY (id, kind) REFERENCES entity (id, kind)
);

-- A role belongs to one organisation, for good.
CREATE TABLE role (
    id           bigint PRIMARY KEY,
    kind         text GENERATED ALWAYS AS ('role') STORED,
    organisation bigint NOT NULL REFERENCES organisation,
    FOREIGN KEY (id, kind) REFERENCES entity (id, kind)
);
