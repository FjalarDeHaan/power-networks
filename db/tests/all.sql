-- all.sql
-- Runs every test. Each one rolls itself back, so nothing is left behind.
--   psql -d powermap -f tests/all.sql

\set ON_ERROR_STOP on
\ir entities.sql
\ir provenance.sql
\ir claims.sql
\ir names.sql
\ir organisations.sql
\ir doing.sql
\ir occupancy.sql
\ir statuses.sql
\ir powers.sql
\ir virtue.sql
\ir authority.sql
\ir conditions.sql
\ir obligations.sql
\ir flows.sql
