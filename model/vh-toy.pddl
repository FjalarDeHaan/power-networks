; ===========================================================================
; Virtual hospital — PROBLEM (THE DATA, snapshot Oct 2026)
;
; Every fact is tagged  ; P = public record  A = our assumption  E = needs elicitation
; Office holders per data/sources.md (press-sourced, M). Unnamed persons are
; placeholders: we name roles, not people we have not verified.
; ===========================================================================

(define (problem vh-permanent)
  (:domain power-networks)

  (:objects
    ; persons
    carroll brooks stitt
    doh-sec-p scv-ceo-p
    austin-chair-p rmh-chair-p candidate-p
    vhia-p anmf-p asmof-p                         - person
    ; roles
    premier treasurer health-minister
    doh-secretary scv-ceo
    austin-board-chair rmh-board-chair
    vhia-ceo anmf-secretary asmof-rep             - role
    ; organisations (view only) and services
    vic-cabinet doh scv vhia anmf ama-asmof       - org
    austin rmh                                    - service
    virtual-hospital                              - program)

  (:init
    ; --- occupancy ---------------------------------------------------------
    (occupies carroll premier)                    ; P (M: press)
    (occupies brooks treasurer)                   ; P (M: press)
    (occupies stitt health-minister)              ; P (M: press)
    (occupies doh-sec-p doh-secretary)            ; P (role), person unnamed
    (occupies scv-ceo-p scv-ceo)                  ; P (role), person unnamed
    (occupies austin-chair-p austin-board-chair)  ; P (role), person unnamed
    (occupies rmh-chair-p rmh-board-chair)        ; P (role), person unnamed
    (occupies vhia-p vhia-ceo)                    ; A
    (occupies anmf-p anmf-secretary)              ; A
    (occupies asmof-p asmof-rep)                  ; A

    ; --- containment (view only) -------------------------------------------
    (part-of premier vic-cabinet) (part-of treasurer vic-cabinet)
    (part-of health-minister vic-cabinet)
    (part-of doh-secretary doh) (part-of scv-ceo scv)
    (part-of austin-board-chair austin) (part-of rmh-board-chair rmh)
    (part-of vhia-ceo vhia) (part-of anmf-secretary anmf)
    (part-of asmof-rep ama-asmof)

    ; --- rules: who must concur --------------------------------------------
    (requires fund virtual-hospital premier)                    ; A (cabinet/ERC collapsed)
    (requires fund virtual-hospital treasurer)                  ; A
    (requires fund virtual-hospital health-minister)            ; A
    (requires sign-sop austin health-minister)                  ; P (SoPs signed by Minister + chair)
    (requires sign-sop austin austin-board-chair)               ; P
    (requires sign-sop rmh health-minister)                     ; P
    (requires sign-sop rmh rmh-board-chair)                     ; P
    (requires issue-guidance virtual-hospital scv-ceo)          ; A (Virtual Care Strategy: DoH + SCV)
    (requires issue-guidance virtual-hospital doh-secretary)    ; A
    (requires agree-workforce virtual-hospital vhia-ceo)        ; A (VHIA represents employers: P)
    (requires agree-workforce virtual-hospital anmf-secretary)  ; A
    (requires agree-workforce virtual-hospital asmof-rep)       ; A
    (requires agree-workforce virtual-hospital doh-secretary)   ; A (DoH oversees bargaining: P)
    (requires appoint austin-board-chair health-minister)       ; P/M (s65T, not verified)
    (requires appoint rmh-board-chair health-minister)          ; P/M
    (can-restructure premier vic-cabinet)                       ; A (machinery of govt)
    (can-restructure premier doh)                               ; A
    (can-restructure premier scv)                               ; A
    ; boards, unions, VHIA: not restructurable by government    ; A (statutory/independent)

    ; --- conditions already in place ---------------------------------------
    (admitted-funding virtual-hospital)           ; P (IHACPA; Vic HITH = admitted)

    ; --- the coalition under test (Julia rewrites these) --------------------
    (on-board carroll) (on-board brooks) (on-board stitt)
    (on-board doh-sec-p) (on-board scv-ceo-p)
    (on-board austin-chair-p) (on-board candidate-p)
    (on-board vhia-p) (on-board anmf-p) (on-board asmof-p)
    ; rmh-chair-p NOT on board: is there a pathway around RMH's board?
    ; (caretaker)   ; uncomment: from 3 Nov 2026
  )

  (:goal (and (funded virtual-hospital)
              (in-sop virtual-hospital austin)
              (in-sop virtual-hospital rmh)
              (guidance virtual-hospital)
              (workforce-agreed virtual-hospital)))
)
