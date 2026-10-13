# PDDL notes — scaling the curve

Read `model/domain.pddl` then `model/vh-toy.pddl`; the comments are the tutorial.

## The core ideas
1. **Domain vs problem.** Domain = vocabulary + act schemas (theory).
   Problem = objects + initial state + goal (data).
2. **Closed world.** A state lists only true facts; anything not listed is false.
3. **Actions are schemas.** `?vars` are bound to objects; the planner tries all
   bindings ("grounding"). Watch the count: `transfer-requirement` has five
   parameters, so it grounds into thousands of acts.
4. **Effects add and delete.** Deletes make order matter.
5. **Quantifiers** (`exists`, `forall … imply`) let acts refer to "all roles
   required" without naming them. Requires ADL features.
6. **Derived predicates** (`:derived`) define a fact by a rule rather than
   storing it: `active` = occupied by someone on board.
7. **The planner answers one question**: is there any sequence of acts from
   :init to a goal state? Coalition loops and comparisons are Julia's job.

## Exercises (predict first, then check against plans/)
1. Default problem: why is the appointment step needed, and why must it come
   *after* the Austin sign-off in scenario s4?
2. s3 (doctors off board): why is there no workaround via appointment or
   restructuring?
3. Make `transfer-requirement` unscoped again (drop the `part-of` lines).
   What does the planner do with s3? Is that realistic?
4. Which roles are veto points in the default problem if *everyone* is on
   board except one? (Loop over persons.)

## Running a planner
Fast Downward (C++/Python, builds with `./build.py`):
    ./fast-downward.py model/domain.pddl model/vh-toy.pddl --search "lazy_greedy([ff()])"
Blind search (`astar(blind())`) is too slow here because of the grounding
count. PDDL.jl/SymbolicPlanners.jl: derived-predicate support to be checked.

## References
- Haslum, Lipovetzky, Magazzeni & Muise (2019), *An Introduction to the
  Planning Domain Definition Language*, Morgan & Claypool.
- Fast Downward: https://github.com/aibasel/downward
- PDDL.jl: https://github.com/JuliaPlanners/PDDL.jl
