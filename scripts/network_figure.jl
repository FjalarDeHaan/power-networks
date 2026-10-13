# Draw the power network for a scenario: roles → decisions → conditions,
# with the pathway (if any) numbered, or the veto points (if none) in red,
# plus a short narrative of what the picture says.
#
# Deps (once):  ]add Graphs GraphMakie CairoMakie
# Run:          julia --project scripts/network_figure.jl
#   → docs/fig-<scenario>.png for each scenario, plus docs/fig-overview.png
#
# Reads problem files (model/) and pre-computed planner results (plans/):
#   <scenario>.plan     the pathway, or UNSOLVABLE
#   <scenario>.pivotal  veto roles (whose occupant joining alone makes it reachable)
#   <scenario>.reach    goal conditions reachable on their own
# These come from Fast Downward for now; PDDL.jl/SymbolicPlanners can replace that.
#
# DISPLAY-ONLY tables (ACTS, EFFECT, PRE, CARETAKER_BLOCKS) mirror
# model/domain.pddl so the picture can be drawn without a PDDL interpreter.
# They decide nothing: the planner does. NARRATIVE is hand-written per
# scenario and must be kept in step with plans/ when the model changes.

using Graphs, GraphMakie, CairoMakie

const ROOT = joinpath(@__DIR__, "..")

# ---------------------------------------------------------------------------
# Minimal s-expression reading (plain string operations, no regex)
# ---------------------------------------------------------------------------

strip_comments(text) =
    join([first(split(line, ';'; limit = 2)) for line in split(text, '\n')], '\n')

tokens(text) = split(replace(strip_comments(text), "(" => " ( ", ")" => " ) "))

function parse_sexpr(toks, i = 1)
    if toks[i] == "("
        lst = Any[]
        i += 1
        while toks[i] != ")"
            e, i = parse_sexpr(toks, i)
            push!(lst, e)
        end
        return lst, i + 1
    end
    return lowercase(String(toks[i])), i + 1
end

read_sexpr(path) = first(parse_sexpr(tokens(read(path, String))))

function section(problem, key)
    for part in problem
        part isa Vector && !isempty(part) && part[1] == key && return part[2:end]
    end
    error("section $key not found")
end

read_lines(path) = isfile(path) ? String.(filter(!isempty, strip.(readlines(path)))) : String[]

function read_plan(path)
    lines = read_lines(path)
    (isempty(lines) || lines[1] == "UNSOLVABLE") && return nothing
    return [first(parse_sexpr(tokens(l))) for l in lines]
end

# ---------------------------------------------------------------------------
# Display tables (mirror domain.pddl; see header)
# ---------------------------------------------------------------------------

const ACTS = Dict(                       # plan action → (acttype, object)
    "fund-recurrent"              => a -> ("fund", a[1]),
    "sign-into-sop"               => a -> ("sign-sop", a[2]),
    "issue-model-of-care"         => a -> ("issue-guidance", a[1]),
    "agree-workforce-arrangement" => a -> ("agree-workforce", a[1]),
    "appoint-to-role"             => a -> ("appoint", a[1]),
)
const EFFECT = Dict(                     # (object, program) → condition key
    "fund"            => (x, p) -> "funded $x",
    "sign-sop"        => (x, p) -> "in-sop $p $x",
    "issue-guidance"  => (x, p) -> "guidance $x",
    "agree-workforce" => (x, p) -> "workforce-agreed $x",
)
const PRE = Dict(                        # conditions an act needs first
    "fund"     => (x, p) -> ["admitted-funding $x"],
    "sign-sop" => (x, p) -> ["funded $p"],
)
pre(a, x, p) = haskey(PRE, a) ? PRE[a](x, p) : String[]
const CARETAKER_BLOCKS = Set(["fund", "appoint"])

const LABELS = Dict(                     # plain vocabulary
    "premier" => "Premier", "treasurer" => "Treasurer",
    "health-minister" => "Health Minister", "doh-secretary" => "DoH Secretary",
    "scv-ceo" => "Safer Care Vic", "austin-board-chair" => "Austin board chair",
    "rmh-board-chair" => "RMH board chair", "vhia-ceo" => "VHIA (employers)",
    "anmf-secretary" => "ANMF (nurses)", "asmof-rep" => "AMA/ASMOF (doctors)",
    "fund virtual-hospital" => "Fund recurrently",
    "sign-sop austin" => "Austin SoP sign-off", "sign-sop rmh" => "RMH SoP sign-off",
    "issue-guidance virtual-hospital" => "Issue model of care",
    "agree-workforce virtual-hospital" => "Agree workforce terms",
    "appoint rmh-board-chair" => "Appoint RMH chair",
    "appoint austin-board-chair" => "Appoint Austin chair",
    "admitted-funding virtual-hospital" => "Priced as admitted care",
    "funded virtual-hospital" => "Recurrent funding",
    "in-sop virtual-hospital austin" => "In Austin's SoP",
    "in-sop virtual-hospital rmh" => "In RMH's SoP",
    "guidance virtual-hospital" => "Statewide model of care",
    "workforce-agreed virtual-hospital" => "Workforce arrangement",
    "caretaker" => "Caretaker period",
)
label(k) = get(LABELS, k, replace(k, "-" => " "))
person_label(p) = endswith(p, "-p") ? "" : uppercasefirst(p)

const COL = (
    active = "#2b5d8a", inactive = "#b8b8b8", veto = "#c0392b",
    act_plan = "#e08a2c", act_open = "#f3c99a", act_blocked = "#dddddd",
    cond_init = "#6a9a5b", cond_done = "#d4b106", cond_reach = "#efe08f",
    cond_none = "#dddddd",
    edge_req = "#2b5d8a", edge_off = "#cccccc", edge_pre = "#6a9a5b",
    edge_eff = "#555555",
)

# ---------------------------------------------------------------------------
# Narratives (hand-written; keep in step with plans/)
# ---------------------------------------------------------------------------

const NARRATIVE = Dict(
"vh-toy" => """
What the picture says
• RMH's board chair is not on board (grey);
  everyone else is (blue).
• 1. Cabinet (Premier, Treasurer, Health
  Minister) funds the virtual hospital
  recurrently. Possible because it is
  already priced as admitted hospital care.
• 2. Austin's board chair and the Minister
  write it into Austin's Statement of
  Priorities (SoP): the annual agreement on
  what Austin delivers. Needs funding first.
• 3. The Minister appoints a new RMH chair
  (red: replaces the current one).
• 4. The new chair and the Minister sign
  RMH's SoP. Needs funding and step 3.
• 5–6. Safer Care Vic and the Department
  issue a statewide model of care; employers,
  unions and the Department agree workforce
  terms. These can happen at any time.

Reading: an unwilling RMH board can be
worked around, but only through the
Minister's appointment power, and only
once funding is secured.""",
"s2-caretaker" => """
What the picture says
• Caretaker period (from 3 Nov 2026 until a
  new government is sworn in): no major
  funding decisions or significant
  appointments.
• Funding is blocked (red star), so neither
  SoP can be signed: both need funding first.
• Model of care and workforce terms remain
  possible on their own (pale gold).

Reading: nothing that makes the virtual
hospital permanent can happen before the
election. The next realistic vehicle is the
2027/28 Budget, under whoever wins.""",
"s3-doctors-off" => """
What the picture says
• AMA Victoria/ASMOF (the senior doctors'
  union) is not on board. Red: a veto point.
• Without them, workforce terms cannot be
  agreed, so the workforce arrangement is
  out of reach (grey).
• Everything else is reachable on its own
  (pale gold), including RMH's SoP via the
  appointment route.
• Permanence is defined as all five
  conditions together, so one missing party
  sinks the package.

Reading: holds only if a new workforce
agreement is genuinely required. That is
our weakest assumption.""",
"s4-no-candidate" => """
What the picture says
• No outside candidate for RMH's board is on
  board.
• 1–2. Funding; then Austin's SoP is signed.
• 3. The Minister replaces Austin's chair with
  an appointee who is not on board, freeing
  Austin's chair...
• 4. ...whom she then appoints to chair RMH.
• 5. The moved chair signs RMH's SoP.
  Order matters: Austin had to sign before
  its chair moved.
• 6–7. Model of care and workforce terms.

Reading: legal in the model, absurd in
reality. Appointment is modelled far too
freely (no terms, no merit process).""",
"s5-secretary-off" => """
What the picture says
• The Department Secretary is not on board.
  Red: a veto point.
• The Secretary is required for both the
  statewide model of care and the workforce
  terms, and in the toy no other Department
  role can take this over.
• Funding and both SoPs remain reachable on
  their own (pale gold).

Reading: partly an artefact of a one-role
Department, but it points at the Department
as the system's central coordinator.""",
)

# ---------------------------------------------------------------------------
# Build the graph for one scenario
# ---------------------------------------------------------------------------

function scenario_graph(name, problem_path)
    prob = read_sexpr(problem_path)
    init = [f for f in section(prob, ":init") if f isa Vector]
    goal = section(prob, ":goal")[1][2:end]                 # strip the 'and'
    plan = read_plan(joinpath(ROOT, "plans", "$name.plan"))
    veto  = Set(read_lines(joinpath(ROOT, "plans", "$name.pivotal")))
    reach = Set(read_lines(joinpath(ROOT, "plans", "$name.reach")))

    facts(pred) = [f[2:end] for f in init if f[1] == pred]
    occupant  = Dict(r => p for (p, r) in facts("occupies"))
    role_of   = Dict(p => r for (p, r) in facts("occupies"))
    onboard   = Set(only.(facts("on-board")))
    requires  = facts("requires")                            # (a, x, r)
    org_of    = Dict(r => o for (r, o) in facts("part-of"))
    caretaker = any(f -> f[1] == "caretaker", init)
    program   = only(facts("admitted-funding"))[1]           # ASSUMPTION: one program
    active(r) = haskey(occupant, r) && occupant[r] in onboard

    # the pathway: act key => step; appointments: role => (step, new person)
    step = Dict{String,Int}()
    appointed = Dict{String,Tuple{Int,String}}()
    if plan !== nothing
        for (i, a) in enumerate(plan)
            t, x = ACTS[a[1]](a[2:end])
            step["$t $x"] = i
            t == "appoint" && (appointed[x] = (i, a[3]))
        end
    end

    acts = unique([(a, x) for (a, x, _) in requires])
    filter!(ax -> ax[1] != "appoint" || haskey(appointed, ax[2]), acts)
    needs(a, x) = [r for (a2, x2, r) in requires if a2 == a && x2 == x]
    effect(a, x) = a == "appoint" ? "" : EFFECT[a](x, program)
    # does requirement r of act k come from the new appointee?
    via_new(r, k) = haskey(appointed, r) && haskey(step, k) && step[k] > appointed[r][1]

    function act_kind(a, x)
        k = "$a $x"
        haskey(step, k) && return :act_plan
        caretaker && a in CARETAKER_BLOCKS && return :act_blocked
        any(r -> r in veto, needs(a, x)) && return :act_blocked
        effect(a, x) in reach && return :act_open
        return :act_blocked
    end

    # ---- nodes ----
    nodes = Tuple{String,Symbol}[]
    add!(k, kind) = (any(n -> n[1] == k, nodes) || push!(nodes, (k, kind)); k)
    roles = sort(unique([r for (a, x) in acts for r in needs(a, x)]),
                 by = r -> (get(org_of, r, "zz"), r))
    for r in roles
        add!(r, r in veto ? :veto : active(r) ? :active : :inactive)
    end
    conds_init = ["admitted-funding $program"]
    foreach(c -> add!(c, :cond_init), conds_init)
    caretaker && add!("caretaker", :caretaker)
    for (r, (i, p)) in appointed
        add!("new:$r", p in onboard ? :appointee : :appointee_out)
    end
    for (a, x) in acts
        add!("$a $x", act_kind(a, x))
    end
    goal_keys = [join(g, " ") for g in goal]
    for g in goal_keys
        kind = plan !== nothing ? :cond_done : g in reach ? :cond_reach : :cond_none
        add!(g, kind)
    end
    idx = Dict(n[1] => i for (i, n) in enumerate(nodes))

    # ---- edges: (from, to, kind) ----
    edges = Tuple{String,String,Symbol}[]
    for (a, x) in acts
        k = "$a $x"
        for r in needs(a, x)
            if via_new(r, k)
                push!(edges, ("new:$r", k, :req))
            else
                push!(edges, (r, k, r in veto ? :veto : active(r) ? :req : :off))
            end
        end
        for c in pre(a, x, program)
            haskey(idx, c) && push!(edges, (c, k, :pre))
        end
        if a == "appoint"
            push!(edges, (x, k, :replaced))                  # current holder is replaced
            push!(edges, (k, "new:$x", :eff))                # ...by the appointee
        else
            e = effect(a, x)
            haskey(idx, e) && push!(edges, (k, e, :eff))
        end
        caretaker && a in CARETAKER_BLOCKS && push!(edges, ("caretaker", k, :veto))
    end

    # ---- layers: who (0) → decisions → conditions, following dependencies
    layer = Dict{String,Int}(n[1] => 0 for n in nodes
                             if n[2] in (:active, :inactive, :veto, :cond_init, :caretaker))
    for _ in 1:5
        for (a, x) in acts
            k = "$a $x"
            ins = [e[1] for e in edges if e[2] == k && haskey(layer, e[1])]
            layer[k] = max(1, 1 + maximum((layer[i] for i in ins), init = 0))
            if a == "appoint"
                layer["new:$x"] = layer[k] + 1
            else
                layer[effect(a, x)] = layer[k] + 1
            end
        end
    end
    for g in goal_keys
        haskey(layer, g) || (layer[g] = 2)
    end
    used_as_pre = Set(c for (a, x) in acts for c in pre(a, x, program))
    lastcol = maximum(layer[g] for g in goal_keys)
    foreach(g -> g in used_as_pre || (layer[g] = lastcol), goal_keys)

    return (; name, nodes, edges, idx, layer, step, occupant, role_of, plan, appointed)
end

# ---------------------------------------------------------------------------
# Layout: x by layer; within a layer, order by the mean height of a node's
# predecessors (reduces crossings), then spread evenly.
# ---------------------------------------------------------------------------

function positions(s)
    H = maximum(count(n -> s.layer[n[1]] == L, s.nodes) for L in unique(values(s.layer)))
    y = Dict{String,Float64}()
    for L in sort(unique(values(s.layer)))
        members = [n[1] for n in s.nodes if s.layer[n[1]] == L]
        if L > 0
            bary = k -> begin
                ps = [y[e[1]] for e in s.edges if e[2] == k && haskey(y, e[1])]
                isempty(ps) ? 0.0 : sum(ps) / length(ps)
            end
            sort!(members, by = m -> -bary(m))
        end
        k = length(members)
        for (j, m) in enumerate(members)
            y[m] = H * ((k + 1) / 2 - j) / k
        end
    end
    return [Point2f(2.4f0 * s.layer[n[1]], y[n[1]]) for n in s.nodes]
end

# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

const STYLE = Dict(
    :active => (:circle, COL.active), :inactive => (:circle, COL.inactive),
    :veto => (:circle, COL.veto),
    :appointee => (:circle, COL.active), :appointee_out => (:circle, COL.inactive),
    :act_plan => (:rect, COL.act_plan), :act_open => (:rect, COL.act_open),
    :act_blocked => (:rect, COL.act_blocked),
    :cond_init => (:diamond, COL.cond_init), :cond_done => (:diamond, COL.cond_done),
    :cond_reach => (:diamond, COL.cond_reach), :cond_none => (:diamond, COL.cond_none),
    :caretaker => (:star5, COL.veto),
)
const ECOL = Dict(:req => COL.edge_req, :off => COL.edge_off, :pre => COL.edge_pre,
                  :eff => COL.edge_eff, :replaced => COL.veto, :veto => COL.veto)

function node_text(s, n)
    k, kind = n
    if kind in (:active, :inactive, :veto)
        p = person_label(get(s.occupant, k, ""))
        return isempty(p) ? label(k) : "$(label(k))\n($p)"
    elseif kind in (:appointee, :appointee_out)
        r = k[5:end]                                        # strip "new:"
        newp = s.appointed[r][2]
        from = get(s.role_of, newp, "")
        who = isempty(from) ? "new appointee" : "moved from $(label(from))"
        return "$(label(r))\n($who)"
    end
    haskey(s.step, k) && return "$(s.step[k]). $(label(k))"
    return label(k)
end

function draw!(ax, s)
    g = SimpleDiGraph(length(s.nodes))
    for (a, b, _) in s.edges
        add_edge!(g, s.idx[a], s.idx[b])
    end
    pos = positions(s)
    ekind = Dict((s.idx[a], s.idx[b]) => k for (a, b, k) in s.edges)
    graphplot!(ax, g;
        layout = pos,
        node_marker = [STYLE[n[2]][1] for n in s.nodes],
        node_color = [STYLE[n[2]][2] for n in s.nodes],
        node_size = 24,
        nlabels = [node_text(s, n) for n in s.nodes],
        nlabels_align = (:center, :top),
        nlabels_offset = Point2f(0, -0.25),
        nlabels_fontsize = 11,
        edge_color = [ECOL[ekind[(src(e), dst(e))]] for e in Graphs.edges(g)],
        arrow_show = true,
        arrow_size = 10,
    )
    hidedecorations!(ax); hidespines!(ax)
    xmax = 2.4 * maximum(values(s.layer))
    xlims!(ax, -1.6, xmax + 1.6)
    return ax
end

narrative!(cell, s) = Label(cell, NARRATIVE[s.name];
    justification = :left, halign = :left, valign = :top,
    fontsize = 13, tellheight = false, tellwidth = false)

const KEY = "Circles: roles (blue on board, grey not, red veto point).  " *
            "Squares: decisions (orange numbered = pathway step; pale = possible; grey = blocked).  " *
            "Diamonds: conditions (green in place, gold achieved, pale gold reachable alone, grey out of reach).  " *
            "Red lines: replaces / blocks."

const SCENARIOS = [
    ("vh-toy",           "model/vh-toy.pddl",                    "Pathway with RMH's board chair not on board"),
    ("s2-caretaker",     "model/scenarios/s2-caretaker.pddl",     "Caretaker period"),
    ("s3-doctors-off",   "model/scenarios/s3-doctors-off.pddl",   "Doctors' union not on board"),
    ("s4-no-candidate",  "model/scenarios/s4-no-candidate.pddl",  "No ready candidate for RMH's board"),
    ("s5-secretary-off", "model/scenarios/s5-secretary-off.pddl", "DoH Secretary not on board"),
]

mkpath(joinpath(ROOT, "docs"))
built = Dict{String,Any}()
for (name, prob, title) in SCENARIOS
    s = scenario_graph(name, joinpath(ROOT, prob))
    built[name] = (s, title)
    fig = Figure(size = (1700, 800))
    draw!(Axis(fig[1, 1]; title = title, titlesize = 16), s)
    narrative!(fig[1, 2], s)
    colsize!(fig.layout, 2, Fixed(400))
    Label(fig[2, 1:2], KEY; fontsize = 11, tellwidth = false)
    save(joinpath(ROOT, "docs", "fig-$name.png"), fig)
    println("saved docs/fig-$name.png")
end

# Two-panel overview figure: a pathway exists vs. a veto point
fig = Figure(size = (1700, 1550))
for (row, name) in enumerate(["vh-toy", "s3-doctors-off"])
    s, title = built[name]
    draw!(Axis(fig[row, 1]; title = title, titlesize = 16), s)
    narrative!(fig[row, 2], s)
end
colsize!(fig.layout, 2, Fixed(400))
Label(fig[3, 1:2], KEY; fontsize = 11, tellwidth = false)
save(joinpath(ROOT, "docs", "fig-overview.png"), fig)
println("saved docs/fig-overview.png")
