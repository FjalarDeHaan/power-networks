# Map of Victoria's health power network

A map of who can do what in Victorian health service provision, built from
public documents. Every claim taken from a document points to the passage it
rests on.

Work in progress: the schema is being built and there are no data yet.

## Layout

```
db/schema/   the database (PostgreSQL 18), one file per subject
db/tests/    what the database must accept and refuse
data/        the data, one CSV file per table (to come)
private/     not in the repository, see below
```

The CSV files are the master copy and the database is built from them. Make
corrections in the CSV files, not in the database.

## What is not here

The text of the passages is not in this repository, because much of it is
legislation under copyright. The repository says which document and which
section each passage comes from, so anyone can look it up at the source.

Questions about the data can be sent to Fjalar de Haan.
