-- build.sql
-- Builds the complete, current schema in an empty database, all or nothing:
--   createdb powermap
--   psql -d powermap -f schema/build.sql
-- The order matters: each file may refer only to tables from the files above it.

\set ON_ERROR_STOP on
BEGIN;
\ir entities.sql
\ir provenance.sql
\ir claims.sql
\ir names.sql
\ir organisations.sql
\ir doing.sql
\ir occupancy.sql
\ir statuses.sql
\ir powers.sql
\ir authority.sql
\ir obligations.sql
\ir conditions.sql
\ir liabilities.sql
\ir flows.sql
COMMIT;
