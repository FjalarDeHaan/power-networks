# Ontology of the power network model (working draft, Oct 2026)

Settled in conversation, 12–13 Oct 2026. Changes to this file are theory changes.

## Categories

| Category | Test | Notes |
|---|---|---|
| **Person** | is a bearer | Data. The prime movers: every chain of acting ends in persons. A person acts *as* a role-holder, including as themselves (the **ego role**, whose bundle holds the informal powers that travel with the person). Persons appear in acts only as *objects* (who is appointed), never as subjects. Need not be human. |
| **Role** | can be occupied | A position with a bundle of powers. Persistent nominal identity; content may change. A role acts when it is **active**: occupied by someone on board. |
| **Organisation** | is a set of rules and roles | A collective agent. An institution from inside, a player from outside (Ostrom's nested action situations). Roles may be held by persons or by other organisations; holding may be circular, acting must form a DAG. An individual agent is the limit case: one ego role. |
| **Object** (PDDL: various types) | is only acted upon | Institutional objects: programs, services as objects of agreements, funding lines, agreements, models of care. Can become agents (a program institutionalised as a service). |

Not categories: **facts** (predicates over the above; a state is the set of true facts) and **acts** (PDDL actions).

## Rules

- **What an act does** (its effects) is theory: `model/domain.pddl`.
- **Who may do it, and when** is data: `(requires ?act ?object ?role)` — all listed roles must be active (AND). Changeable by acts.
- Maps onto Crawford & Ostrom's ADICO: aIm in the domain; Attributes and Conditions in the data; Or-else (sanction) = Kelsen's reading of duties, not yet modelled.
- Ostrom's rule types present so far: position (roles), boundary (appointment), choice (`requires`), aggregation (AND over listed roles). Collective-choice level: `transfer-requirement`.
- **Second-order powers must be scoped.** Unscoped restructuring lets any veto be handed to a friendly role (the planner found this on its first run). Current scope: within one organisation.

## Coalition

Which persons are on board. Not a state of the world; set per problem.

## References

- Crawford, S. E. S. & Ostrom, E. (1995). A grammar of institutions. *American Political Science Review* 89(3).
- Ostrom, E. (2005). *Understanding Institutional Diversity*. Princeton UP.
- North, D. C. (1990). *Institutions, Institutional Change and Economic Performance*. Cambridge UP.
- Searle, J. R. (1995). *The Construction of Social Reality*; (2010) *Making the Social World*.
- von Wright, G. H. (1963). *Norm and Action*.
