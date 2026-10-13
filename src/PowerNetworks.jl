module PowerNetworks

# Three layers (see CLAUDE.md):
#   model/domain.pddl  — the theory (act schemas). Single source of semantics.
#   model/*.pddl       — problems (data snapshots); later generated from Postgres.
#   this module        — loading, coalition loop, search, analysis.
#
# Dependencies: run `]add PDDL SymbolicPlanners` in this project once.

using PDDL
using SymbolicPlanners

export load_model, relaxed_closure, feasible, find_plan,
       minimal_coalitions, blockers

const MODEL_DIR = joinpath(@__DIR__, "..", "model")

# ---------------------------------------------------------------------------
# Loading (plumbing)
# ---------------------------------------------------------------------------

"""
    load_model(problem_file; domain_file="domain.pddl") -> (domain, problem)

Parse the domain (theory) and a problem (snapshot) from `model/`.
"""
function load_model(problem_file::AbstractString;
                    domain_file::AbstractString = "domain.pddl")
    # ASSUMPTION: PDDL.jl's load_domain/load_problem accept file paths
    # (per its Getting Started docs; verify on first run).
    domain  = load_domain(joinpath(MODEL_DIR, domain_file))
    problem = load_problem(joinpath(MODEL_DIR, problem_file))
    return domain, problem
end

# ---------------------------------------------------------------------------
# Search (to be developed together)
# ---------------------------------------------------------------------------

"""
    find_plan(domain, problem) -> plan or nothing

Full search over states (deletes respected). A plan is a sequence of acts.
"""
find_plan(domain, problem) = error("TODO: together")

"""
    relaxed_closure(domain, problem) -> Set of facts

Delete-relaxed fixed point: all facts reachable if no act ever makes
anything false. Over-approximates `find_plan`: if the goal is not in the
relaxed closure, no plan exists.
"""
relaxed_closure(domain, problem) = error("TODO: together")

"""
    feasible(domain, problem, coalition) -> Bool

Is the goal reachable when only `coalition` members act?
"""
feasible(domain, problem, coalition) = error("TODO: together")

"""
    minimal_coalitions(domain, problem, agents) -> Vector{Set}

Inclusion-minimal feasible subsets of `agents`.
"""
minimal_coalitions(domain, problem, agents) = error("TODO: together")

"""
    blockers(domain, problem, agents) -> Set

Definition still open (see CLAUDE.md, open questions).
"""
blockers(domain, problem, agents) = error("TODO: together")

end # module
