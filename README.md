# Map of Victoria's health power network

A map of who can do what in Victorian health service provision, built from
public documents. Every claim taken from a document points to the passage it
rests on.

Work in progress. The data so far cover two questions. Who can replace the board
of a public health service? That comes from the Health Services Act 1988 (Vic),
version 191. And who decides on the payments from the national funding pool to
Victoria's public hospitals? That comes from the Health (Commonwealth State
Funding Arrangements) Act 2012 (Vic), version 005. Both were read by a model
(Claude Opus 5.6). A person checked a random sample of eight of the first 30
rules, all from the first question, see `data/review.csv`. No lawyer has looked
at any of it yet.

This repository began with a toy model that a planner can run. It is no longer
developed, but it is kept complete under the tag
[`toy-v1`](https://github.com/FjalarDeHaan/power-networks/tree/toy-v1).

## Layout

```
db/schema/   the database (PostgreSQL 18), one file per subject
db/tests/    what the database must accept and refuse
data/        the data, one CSV file per table
raw/         files as downloaded, with where, when and under which licence
questions/   questions to ask the database
theory/      the theory behind the map, in bullet points for now
private/     not in the repository, see below
```

The CSV files are the master copy and the database is built from them. Make
corrections in the CSV files, not in the database.

## Try it

```
createdb powermap
psql -d powermap -f db/schema/build.sql
(cd data && psql -d powermap -f load.sql)
psql -d powermap -f questions/board.sql
```

## How to read the data

- Each claim says on what grounds it is made: *stated* in a source, *inferred*
  from sources, or *assumed*. Assumed claims have no source.
- Nothing recorded does not mean that it isn't so.
- Every fragment has a hash of the passage it stands for: the SHA-256 of the
  main text without margin notes, page numbers and marks of repealed text, with
  every stretch of white space turned into a single space.

## What is not here

The text of the passages is not in this repository, because much of it is
legislation under copyright. The repository says which document and which
section each passage comes from, so anyone can look it up at the source.

Questions about the data can be sent to Fjalar J. de Haan.

## Author and licence

Author: Fjalar J. de Haan. Copyright © 2026 The University of Melbourne.

- The CSV files in `data/` are licensed under the Creative Commons Attribution
  4.0 International licence (CC BY 4.0), see `data/LICENSE`.
- The files in `raw/` belong to their publishers and keep their own licences, see
  `raw/README.md`.
- Everything else is free software: you can redistribute it and/or modify it
  under the terms of the GNU General Public License as published by the Free
  Software Foundation, either version 3 of the licence, or (at your option) any
  later version. It comes without any warranty. See `LICENSE`.
