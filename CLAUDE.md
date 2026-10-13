# Power networks — toy model

Shared brief for every Claude session on this repo (Chat and Code tabs alike).
Read it fully before touching code. Fjalar de Haan owns this project.

## Purpose

A toy power-network model of the Victorian Virtual Hospital pilot (Austin
Health + RMH) and what coalition it would need to become permanent. It must
(i) make the principle clear, (ii) show what real data would be needed,
(iii) show that it computes.

## Working mode

Fjalar and Claude develop the model in conversation; Claude consolidates
the agreed understanding into code as it converges. Fjalar decides the
semantics. Claude does not add logic beyond what was discussed: anything
extra is proposed, not written in. Test cases with hand-computed answers
are Fjalar's call.

**Working habits**
- Small, reviewable changes; one concept per change.
- Every assumption about the data or semantics is marked `# ASSUMPTION:`.
- Non-obvious choices get a one-line note in the change description.
- Julia for code; PostgreSQL dialect for SQL.
- No regexes; plain string operations (split, slice) where data allow.
- Do not run `git commit` unless asked. (The repo sits on pCloudDrive; see below.)

## Ontology

See `docs/ontology.md` (authoritative). In short: persons are bearers and
prime movers; roles act when active (occupied by someone on board);
organisations are sets of rules and roles; objects are only acted upon.
What an act does is theory (domain); who may do it is data
(`requires` facts), changeable by acts. Second-order powers must be scoped.

## Three layers — one job each

| Layer | Answers | Contains |
|---|---|---|
| PostgreSQL | What do we know, from where, since when? | Facts with provenance and `daterange` validity. Store of record. (Not in the toy yet.) |
| PDDL | What does the theory say acts are? | `model/domain.pddl`: types, predicates, act schemas. |
| Julia | What follows? | Loading, problem generation, search, coalition loop, analysis. |

- **The PDDL domain is the single source of semantics.** Julia must not
  re-encode acts or rules; the relaxed closure is computed from the parsed
  domain by ignoring delete effects.
- Domain = theory (hand-written, versioned). Problem = data (one snapshot;
  later generated from Postgres at date t, filtered by provenance).
- Assumption sensitivity: generate problems from `:public` facts only vs.
  `:public` + `:assumed` and compare answers.

## States, acts, coalitions

- **State** = set of true atomic facts (a configuration). Occupancy facts
  are part of the state, so the power network at t is a function of the state.
- **Act** = PDDL action: parameters, preconditions (positive and negative),
  effects (add and delete). Powers = who may perform it.
- **Concordance (AND)** = several agent parameters, all `in-coalition`.
  Alternatives (OR) = several actions with the same effect.
- **Coalition** = which agents may act; not a state of the world. Set per
  problem via `(in-coalition ?a)` facts.
- **Two levels of reachability:**
  - *relaxed closure* (ignore deletes): fast, monotone, order-independent;
    if the goal is not reachable here it is unreachable, full stop.
  - *full search / planning*: deletes respected, order matters; gives
    actual paths. Formally STRIPS planning.
- Quota rules (k-of-n) are awkward in PDDL; acceptable for the toy.
- The domain needs ADL + derived predicates. Fast Downward handles it
  (`lazy_greedy([ff()])`; blind search is too slow). Results live in
  `plans/` (`.plan`, or UNSOLVABLE + `.pivotal` veto roles).
- Planning queries: "what coalition is needed" = planning with restricted
  agents, looped; "why did it fail" = explaining unsolvability; agendas
  later = plan/goal recognition.

## Scope of the toy

In: occupancy-based agents, changeable things C1–C9 for "permanence",
appointment powers (with delete effects), defunding, caretaker,
minimal coalitions, blockers, a coarse-vs-fine demo.

Out: agendas, machinery-of-government changes (between anchor points),
quota rules, calibrated weights.

## Open questions (do not silently resolve)

1. Coarse-graining rule for collapsing an org: unanimity ↔ quota ↔ any-member.
2. Active concordance vs. acquiescence (does passivity block?).
3. Whether duties enter the toy at all.

## Data path

Toy: hand-written `model/vh-toy.pddl`. Later: human-curated staging files
(one row per fact, clause-level source) → PostgreSQL (`daterange` validity,
provenance) → Julia generates problem files. Postgres stores; PDDL states
the theory; Julia computes.

## Repo location caveat

The repo lives on pCloudDrive (a FUSE cloud-sync mount). Git on pCloud has a
long trouble-free track record here and is fine, provided git is only run
from one machine at a time (let sync settle before committing elsewhere).
pCloud stores no execute bits, so scripts must be run as `sh script`.
