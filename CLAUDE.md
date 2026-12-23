# Working on the map

Brief for every Claude session in this repository. Read it before you change
anything. Fjalar J. de Haan owns this project.

## What this is

A map of who can do what in Victorian health service provision, built from
public documents. See `README.md`. The toy model that came before it is kept
under the tag `toy-v1` and is no longer developed.

## How we work

- The theory is Fjalar's. Claude may question it, look for gaps and propose
  changes, but only what Fjalar has agreed to becomes part of it.
- Discuss first, then write code or data. What is proposed but not agreed is
  not built.
- Take small steps, one idea per change, so that Fjalar can follow all of it.
- Structure needs a theoretical basis. If a table or column can't be explained
  in terms of the theory, leave it out.
- Be critical, and bring evidence.
- Commit only when asked. Fjalar pushes.

## Fjalar's theory in brief

- An **organisation** provides an **activity** *by means of* a **technology**.
  A **role** holds a **power** *by virtue of* a **status**.
- An **act** is one verb on one thing: establish, dissolve, appoint or remove.
  A **power** is a bundle of acts that can only be used as a whole.
- An **instrument** confers or withdraws a status, or confers a power. Every
  instrument is made by using a power.
- A **condition** is a status that must, or must not, be there. A procedure is
  a chain of statuses, and a veto is not conferring one.
- An **obligation** says that a role must use a power, or an organisation must
  provide an activity. A **liability** is worked out, never stored.

The comments in `db/schema/` say the rest.

## House rules

- PostgreSQL for the database, Julia for other code.
- Prefer single words for column names. If a single word would be vague, raise
  it with Fjalar rather than settle for a vague name.
- Every entry in a vocabulary table says what it means.
- The CSV files in `data/` are the master copy. Correct them, never the
  database.
- `db/schema/` holds the latest complete schema, one file per subject. No
  numbered migrations.
- Every claim is put into our own words, says on what grounds it is made, and
  points to the passage it rests on unless it is assumed.
- An answer that rests on a missing record must say so.
- Files in `raw/` are kept as downloaded, never edited, and only if their
  licence is open. Each has a line in `raw/source.csv`.
- Nothing from `private/` goes into a commit: no text of an Act, no retrieved
  documents, no raw model output.
- Before a commit, build the database from scratch, run `db/tests/all.sql` and
  load the data.
