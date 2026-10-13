# Power networks — toy model

A toy model of power networks, part of my research on power and change in
health systems. Its example is the Victorian Virtual Hospital pilot (Austin
Health and the Royal Melbourne Hospital). It asks one question: **which
coalition of office holders would have to be on board to make the pilot
permanent?**

The toy has three jobs:

1. make the principle clear,
2. show what real data would be needed, and
3. show that it computes.

![Overview figure](docs/fig-overview.png)

## The idea in brief

- A **state** is the set of facts that are currently true, including who
  occupies which role.
- An **act** (such as funding a program, signing it into a Statement of
  Priorities or appointing a board chair) changes the state. *What* an act
  does is theory. *Who* may perform it is data, and acts can change that data.
- A **coalition** is the set of persons on board. A role can act only when
  someone on board occupies it.
- Making the pilot "permanent" is a goal made up of changeable conditions
  (C1–C9: recurrent funding, Statements of Priorities, model of care,
  workforce arrangements, and so on).
- If the goal is reachable, the planner returns the **pathway**, a sequence of
  acts. If it is unreachable, it returns the **veto points**: roles whose
  occupant must join for the goal to become reachable.

This is STRIPS-style planning, and it runs at two levels: a fast *relaxed
closure* that ignores delete effects (if the goal can't be reached there, it
can't be reached at all) and a *full search* that respects order.

See [`docs/ontology.md`](docs/ontology.md) for the authoritative ontology
(persons, roles, organisations, objects).

## Three layers

| Layer | Answers | Where |
|---|---|---|
| PDDL | What does the theory say acts are? | `model/domain.pddl` |
| Julia | What follows? | `src/`, `scripts/` |
| PostgreSQL | What do we know, from where, since when? | not in the toy yet |

The PDDL domain is the single source of semantics. Problem files are data
snapshots. Each fact in them is tagged as public record (P), assumption (A)
or needing elicitation (E).

## Layout

```
model/domain.pddl        theory: types, predicates, act schemas
model/vh-toy.pddl        baseline problem (snapshot Oct 2026)
model/scenarios/         variants: caretaker period, doctors off board,
                         no chair candidate, Secretary off board
plans/                   planner results per scenario:
                           .plan     pathway, or UNSOLVABLE
                           .pivotal  veto roles
                           .reach    goal conditions reachable on their own
scripts/network_figure.jl  draws docs/fig-*.png from model/ and plans/
src/PowerNetworks.jl     Julia module (loading; search to be developed)
test/runtests.jl         hand-computed test cases
data/sources.md          public sources behind the facts, with confidence
docs/                    ontology, PDDL notes, figures
```

## Running

**Planner.** The domain uses ADL and derived predicates.
[Fast Downward](https://github.com/aibasel/downward) handles both:

```sh
./fast-downward.py model/domain.pddl model/vh-toy.pddl --search "lazy_greedy([ff()])"
```

Blind search is too slow because of the grounding count.

**Figures.** Requires Julia and these packages, installed once:
`]add Graphs GraphMakie CairoMakie`.

```sh
julia --project scripts/network_figure.jl
```

This writes `docs/fig-<scenario>.png` for each scenario, plus
`docs/fig-overview.png`.

**Julia module.** Install the dependencies once with
`]add PDDL SymbolicPlanners`. So far only `load_model` is implemented. The
search and coalition functions (`relaxed_closure`, `feasible`, `find_plan`,
`minimal_coalitions`, `blockers`) are stubs for now.

## Status

This is a working toy, not a calibrated model. The office holders and rules
come from public sources (see `data/sources.md`), and most of them still need
checking by hand. Out of scope for the toy: agendas, machinery-of-government
changes, quota (k-of-n) rules and calibrated weights.

## Author

Fjalar de Haan, University of Melbourne.
