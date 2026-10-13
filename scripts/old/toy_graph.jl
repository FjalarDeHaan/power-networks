# Quick visual of the virtual hospital toy as an agents → acts → facts graph.
#
# Deps (once):  ]add Graphs GraphMakie CairoMakie
# Run:          julia --project scripts/toy_graph.jl   → docs/toy_graph.png
#
# TEMPORARY: the grounded acts below are hand-copied from model/vh-toy.pddl
# for a first look. The real version derives them from the parsed domain, so
# the semantics stay in one place (CLAUDE.md). Not yet run — written without
# a Julia install to test against.

using Graphs, GraphMakie, CairoMakie

# --- nodes: (label, kind, layer) -------------------------------------------
# kind ∈ :agent_in, :agent_out, :act, :fact, :goal, :deleted
nodes = [
    ("Brooks\n(Treasurer)",        :agent_in,  0),
    ("Stitt\n(Health Min.)",       :agent_in,  0),
    ("Austin chair",               :agent_in,  0),
    ("RMH chair",                  :agent_out, 0),
    ("Candidate",                  :agent_in,  0),
    ("fund-recurrent",             :act,       1),
    ("appoint-chair\n(RMH)",       :act,       1),
    ("funded-recurrent",           :fact,      2),
    ("RMH chair chairs RMH",       :deleted,   2),
    ("Candidate chairs RMH",       :fact,      2),
    ("mandate-in-SoP\n(Austin)",   :act,       3),
    ("mandate-in-SoP\n(RMH)",      :act,       3),
    ("mandated: Austin",           :goal,      4),
    ("mandated: RMH",              :goal,      4),
]
idx = Dict(first(n) => i for (i, n) in enumerate(nodes))

# --- edges: (from, to, kind) — kind ∈ :can, :pre, :add, :del ---------------
edges = [
    ("Brooks\n(Treasurer)",  "fund-recurrent",          :can),
    ("Stitt\n(Health Min.)", "fund-recurrent",          :can),   # AND
    ("Stitt\n(Health Min.)", "appoint-chair\n(RMH)",    :can),
    ("fund-recurrent",       "funded-recurrent",        :add),
    ("appoint-chair\n(RMH)", "RMH chair chairs RMH",    :del),
    ("appoint-chair\n(RMH)", "Candidate chairs RMH",    :add),
    ("Stitt\n(Health Min.)", "mandate-in-SoP\n(Austin)", :can),
    ("Austin chair",         "mandate-in-SoP\n(Austin)", :can),
    ("funded-recurrent",     "mandate-in-SoP\n(Austin)", :pre),
    ("Stitt\n(Health Min.)", "mandate-in-SoP\n(RMH)",   :can),
    ("Candidate",            "mandate-in-SoP\n(RMH)",   :can),
    ("Candidate chairs RMH", "mandate-in-SoP\n(RMH)",   :pre),
    ("funded-recurrent",     "mandate-in-SoP\n(RMH)",   :pre),
    ("mandate-in-SoP\n(Austin)", "mandated: Austin",    :add),
    ("mandate-in-SoP\n(RMH)",    "mandated: RMH",       :add),
]

g = SimpleDiGraph(length(nodes))
for (a, b, _) in edges
    add_edge!(g, idx[a], idx[b])
end

# --- layered layout: x = layer, y spread within the layer -------------------
pos = Vector{Point2f}(undef, length(nodes))
for layer in unique(last.(nodes))
    members = findall(n -> last(n) == layer, nodes)
    k = length(members)
    for (j, i) in enumerate(members)
        pos[i] = Point2f(2.2f0 * layer, (k + 1) / 2 - j)
    end
end

# --- styling ---------------------------------------------------------------
style = Dict(
    :agent_in  => (:circle,  "#2b5d8a"),
    :agent_out => (:circle,  "#b8b8b8"),
    :act       => (:rect,    "#e08a2c"),
    :fact      => (:diamond, "#6a9a5b"),
    :goal      => (:diamond, "#d4b106"),
    :deleted   => (:diamond, "#b8b8b8"),
)
ecol = Dict(:can => "#2b5d8a", :pre => "#6a9a5b", :add => "#555555", :del => "#c0392b")

# Graphs.jl may order edges differently from our list; colour by lookup.
ekind = Dict((idx[a], idx[b]) => k for (a, b, k) in edges)
edge_colors = [ecol[ekind[(src(e), dst(e))]] for e in Graphs.edges(g)]

fig = Figure(size = (1200, 650))
ax = Axis(fig[1, 1]; title = "Virtual hospital → permanent: one coalition, one plan")
graphplot!(ax, g;
    layout       = pos,                       # ASSUMPTION: positions vector accepted
    node_marker  = [style[n[2]][1] for n in nodes],
    node_color   = [style[n[2]][2] for n in nodes],
    node_size    = 26,
    nlabels      = [first(n) for n in nodes],
    nlabels_align = (:center, :top),
    nlabels_offset = Point2f(0, -0.18),
    nlabels_fontsize = 11,
    edge_color   = edge_colors,
    arrow_show   = true,
    arrow_size   = 12,
)
hidedecorations!(ax); hidespines!(ax)
xlims!(ax, -1, 2.2 * 4 + 1)

mkpath(joinpath(@__DIR__, "..", "docs"))
save(joinpath(@__DIR__, "..", "docs", "toy_graph.png"), fig)
println("saved docs/toy_graph.png")
