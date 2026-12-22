-- provenance.sql
-- Where does it say so, and who read it?
-- Documents, the passages we cut from them, and the readers who did the cutting.
-- What a passage *means* is a claim, and claims have their own file.

-- What we may do with a document's text. "republish" decides whether the
-- text itself can go into a public release.
CREATE TABLE licence (
    name        text PRIMARY KEY,
    republish   boolean NOT NULL,
    description text NOT NULL
);

INSERT INTO licence (name, republish, description) VALUES
    ('CC BY 4.0', true,
     'Free to republish with attribution. Covers most vic.gov.au content.'),
    ('Victorian legislation', false,
     'Government Printer copyright; authorised versions are for personal use only. Cite it, do not republish it.'),
    ('unknown', false,
     'Not checked yet, so treated as not republishable.');

-- A document as retrieved. Each version of an Act is its own source, and all
-- of them point to the same instrument. A media release has no instrument.
CREATE TABLE source (
    id         bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    title      text NOT NULL,
    version    text,                             -- as the publisher states it
    instrument bigint REFERENCES instrument,     -- the instrument this is the text of, if any
    url        text,
    retrieved  timestamptz NOT NULL,
    hash       text NOT NULL UNIQUE CHECK (length(hash) = 64),  -- sha256 of the file
    licence    text NOT NULL DEFAULT 'unknown' REFERENCES licence
);

-- A reader: a human or a model.
CREATE TABLE agent (
    id   bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    type text NOT NULL CHECK (type IN ('human', 'model')),
    name text NOT NULL UNIQUE                    -- 'claude-opus-5-6', not 'Claude'
);

-- One sitting of reading, by one reader, under one set of instructions.
CREATE TABLE run (
    id       bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    agent    bigint NOT NULL REFERENCES agent,
    started  timestamptz NOT NULL,
    protocol text NOT NULL,                      -- version of the reading instructions
    harness  text,                               -- models only: the software around the model
    session  text,                               -- models only: link to the conversation
    output   jsonb                               -- models only: raw output, never published
);

-- A passage cut from a source.
CREATE TABLE fragment (
    id      bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source  bigint NOT NULL REFERENCES source,
    locator text NOT NULL,                       -- 's 12(1)(a)' or 'p 14'
    span    int4range CHECK (NOT isempty(span)), -- characters; unstructured documents only
    text    text NOT NULL,
    run     bigint NOT NULL REFERENCES run,      -- who found it
    UNIQUE NULLS NOT DISTINCT (source, locator, span)
);

-- What a public release shows: everything except text we may not republish.
-- The hash lets anyone with the document check they have the same passage.
CREATE VIEW fragment_public AS
SELECT f.id, f.source, f.locator, f.span,
       CASE WHEN l.republish THEN f.text END AS text,
       encode(sha256(convert_to(f.text, 'UTF8')), 'hex') AS hash,
       f.run
FROM fragment f
JOIN source  s ON s.id = f.source
JOIN licence l ON l.name = s.licence;
