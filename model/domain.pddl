; ===========================================================================
; Power networks — domain v2 (THE THEORY)
;
; Ontology (see docs/ontology.md):
;   person  — bearers; the prime movers. Appear in acts only as OBJECTS
;             (e.g. who is appointed), never as subjects.
;   role    — positions: what acts. A role acts when it is *active*:
;             occupied by a person who is on board.
;   org     — collective agents = rules + roles. Here only a VIEW
;             (part-of), used for drawing; it does no work in the logic.
;   program, service — institutional objects acts are about.
;   acttype — names of kinds of act, so rules can refer to them as data.
;
; Rules are DATA: (requires ?act ?object ?role) says role ?role must concur
; for act ?act on ?object. All required roles must be active (AND).
; What an act DOES (its effects) is theory and lives here.
; ===========================================================================

(define (domain power-networks)

  (:requirements :strips :typing :negative-preconditions :equality
                 :existential-preconditions :universal-preconditions
                 :derived-predicates)

  (:types person role acttype program org - object
          service - org)

  (:constants fund sign-sop issue-guidance agree-workforce appoint - acttype)

  (:predicates
    ; --- agency -------------------------------------------------------------
    (occupies ?p - person ?r - role)
    (on-board ?p - person)                 ; the coalition (set per problem)
    (active ?r - role)                     ; DERIVED, see below
    ; --- rules (institutions as data) --------------------------------------
    (requires ?a - acttype ?x - object ?r - role)
    (can-restructure ?r - role ?o - org)   ; who may move rules within an org
    ; --- view only ---------------------------------------------------------
    (part-of ?r - role ?o - org)
    ; --- conditions in the world -------------------------------------------
    (admitted-funding ?x - program)        ; C2: national pricing treats it as admitted care
    (funded ?x - program)                  ; C1: recurrent state funding
    (in-sop ?x - program ?s - service)     ; C3: in the service's Statement of Priorities
    (guidance ?x - program)                ; C4: statewide model of care issued
    (workforce-agreed ?x - program)        ; C6: workforce arrangement for virtual roles
    (caretaker)                            ; caretaker conventions in force
  )

  ; A role is active iff someone on board occupies it.
  (:derived (active ?r - role)
    (exists (?p - person) (and (occupies ?p ?r) (on-board ?p))))

  ; NOTE on every act below: the (exists ... requires ...) clause stops an act
  ; with NO listed roles from being free for all (a forall over nothing is true).

  ; C1. Recurrent funding. Needs every required role active, outside
  ; caretaker, and the program must already count as admitted care.
  (:action fund-recurrent
    :parameters (?x - program)
    :precondition (and (exists (?r - role) (requires fund ?x ?r))
                       (forall (?r - role) (imply (requires fund ?x ?r) (active ?r)))
                       (admitted-funding ?x)
                       (not (caretaker)))
    :effect (funded ?x))

  ; C3. A funded program enters a service's Statement of Priorities.
  ; Required roles are per service (each service's own board chair).
  (:action sign-into-sop
    :parameters (?x - program ?s - service)
    :precondition (and (exists (?r - role) (requires sign-sop ?s ?r))
                       (forall (?r - role) (imply (requires sign-sop ?s ?r) (active ?r)))
                       (funded ?x))
    :effect (in-sop ?x ?s))

  ; C4. Statewide model of care.
  (:action issue-model-of-care
    :parameters (?x - program)
    :precondition (and (exists (?r - role) (requires issue-guidance ?x ?r))
                       (forall (?r - role) (imply (requires issue-guidance ?x ?r) (active ?r))))
    :effect (guidance ?x))

  ; C6. Workforce arrangement: employers AND unions (AND as data).
  (:action agree-workforce-arrangement
    :parameters (?x - program)
    :precondition (and (exists (?r - role) (requires agree-workforce ?x ?r))
                       (forall (?r - role) (imply (requires agree-workforce ?x ?r) (active ?r))))
    :effect (workforce-agreed ?x))

  ; Boundary rule as an act: appoint ?new to role ?r, replacing ?old.
  ; Persons appear here only as objects. Who may appoint is data:
  ; (requires appoint ?r ?appointer).
  ; ASSUMPTION: the appointee holds no other role (crude eligibility rule;
  ; stops the Minister appointing herself to a board).
  (:action appoint-to-role
    :parameters (?r - role ?new ?old - person)
    :precondition (and (exists (?a - role) (requires appoint ?rorkforce-agreed vir ?a))
                       (forall (?a - role) (imply (requires appoint ?r ?a) (active ?a)))
                       (occupies ?old ?r) (not (= ?new ?old))
                       (not (exists (?r2 - role) (occupies ?new ?r2)))
                       (not (caretaker)))
    :effect (and (not (occupies ?old ?r)) (occupies ?new ?r)))

  ; Rules changing rules (Ostrom's collective-choice level): a role with
  ; restructuring power over an organisation may move a requirement between
  ; roles *within that organisation*. Without the scope limit the planner
  ; simply hands any veto to a friendly role (first test run did exactly that).
  (:action transfer-requirement
    :parameters (?a - acttype ?x - object ?from ?to - role ?o - org)
    :precondition (and (requires ?a ?x ?from) (not (requires ?a ?x ?to))
                       (part-of ?from ?o) (part-of ?to ?o)
                       (exists (?r - role) (and (can-restructure ?r ?o) (active ?r)))
                       (not (caretaker)))
    :effect (and (not (requires ?a ?x ?from)) (requires ?a ?x ?to)))
)
