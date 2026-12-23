-- load.sql
-- Loads the data into an empty, freshly built database, all or nothing.
-- Run it from this directory, because the file names below are relative:
--   cd data && psql -d powermap -f load.sql

\set ON_ERROR_STOP on
BEGIN;
SET CONSTRAINTS ALL DEFERRED;
\copy entity (id, kind, name, description) FROM 'entity.csv' (FORMAT csv, HEADER match)
\copy organisation (id, ego) FROM 'organisation.csv' (FORMAT csv, HEADER match)
\copy role (id, organisation) FROM 'role.csv' (FORMAT csv, HEADER match)
\copy instrument (id) FROM 'instrument.csv' (FORMAT csv, HEADER match)
\copy activity (id) FROM 'activity.csv' (FORMAT csv, HEADER match)
\copy technology (id) FROM 'technology.csv' (FORMAT csv, HEADER match)
\copy source (id, title, version, instrument, url, retrieved, hash, licence) FROM 'source.csv' (FORMAT csv, HEADER match)
\copy agent (id, type, name) FROM 'agent.csv' (FORMAT csv, HEADER match)
\copy run (id, agent, started, protocol, harness, session) FROM 'run.csv' (FORMAT csv, HEADER match)
\copy fragment (id, source, locator, span, hash, run) FROM 'fragment.csv' (FORMAT csv, HEADER match)
\copy status (name, kind, description) FROM 'status.csv' (FORMAT csv, HEADER match)
\copy claim (id, predicate, valid, ground, run, description) FROM 'claim.csv' (FORMAT csv, HEADER match)
\copy evidence (claim, fragment, function) FROM 'evidence.csv' (FORMAT csv, HEADER match)
\copy existence (id, entity) FROM 'existence.csv' (FORMAT csv, HEADER match)
\copy review (claim, run, agrees, description) FROM 'review.csv' (FORMAT csv, HEADER match)
\copy naming (id, entity, name, instrument) FROM 'naming.csv' (FORMAT csv, HEADER match)
\copy nesting (id, part, whole) FROM 'nesting.csv' (FORMAT csv, HEADER match)
\copy provision (id, organisation, activity, technology) FROM 'provision.csv' (FORMAT csv, HEADER match)
\copy occupancy (id, role, person, organisation) FROM 'occupancy.csv' (FORMAT csv, HEADER match)
\copy standing (id, entity, kind, status, instrument) FROM 'standing.csv' (FORMAT csv, HEADER match)
\copy power (id, role, office, virtue, instrument) FROM 'power.csv' (FORMAT csv, HEADER match)
\copy act (id, power, verb, kind, object, status, own) FROM 'act.csv' (FORMAT csv, HEADER match)
\copy conferral (id, act, status, power, positive, own) FROM 'conferral.csv' (FORMAT csv, HEADER match)
\copy making (id, instrument, power) FROM 'making.csv' (FORMAT csv, HEADER match)
\copy obligation (id, role, office, organisation, virtue, positive, exercise, power, activity, breach, instrument) FROM 'obligation.csv' (FORMAT csv, HEADER match)
\copy condition (id, act, obligation, clause, about, kind, status, positive, joint, discretion, confers) FROM 'condition.csv' (FORMAT csv, HEADER match)

-- New rows get numbers after the last one used here.
SELECT setval(pg_get_serial_sequence('entity', 'id'), max(id)) FROM entity;
SELECT setval(pg_get_serial_sequence('source', 'id'), max(id)) FROM source;
SELECT setval(pg_get_serial_sequence('agent', 'id'), max(id)) FROM agent;
SELECT setval(pg_get_serial_sequence('run', 'id'), max(id)) FROM run;
SELECT setval(pg_get_serial_sequence('fragment', 'id'), max(id)) FROM fragment;
SELECT setval(pg_get_serial_sequence('claim', 'id'), max(id)) FROM claim;
SELECT setval(pg_get_serial_sequence('act', 'id'), max(id)) FROM act;
SELECT setval(pg_get_serial_sequence('conferral', 'id'), max(id)) FROM conferral;
SELECT setval(pg_get_serial_sequence('condition', 'id'), max(id)) FROM condition;
COMMIT;
