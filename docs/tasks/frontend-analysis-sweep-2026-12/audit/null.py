import sys, json, random, statistics as st
sys.path.insert(0, sys.argv[2])
import networkx as nx, analyze as A, inspect
g=json.load(open(sys.argv[1]+'/graph.json'))
DG=nx.DiGraph(); DG.add_nodes_from(n['id'] for n in g['nodes']); DG.add_edges_from((l['source'],l['target']) for l in g['links'])
def run(DG):
    U=DG.to_undirected()
    com=A.detect_communities(U); bt=A.compute_betweenness_centrality(U); co=A.compute_kcore(U)
    return A.compute_structural_signatures(DG,U,com,bt,co)['pattern_match']['scores']
real=run(DG); print('real',real)
# null 1: degree-preserving rewiring of the undirected graph, random reciprocity kept at same rate
rng=random.Random(1); res=[]
U=DG.to_undirected(); recip=sum(1 for u,v in U.edges if DG.has_edge(u,v) and DG.has_edge(v,u))/U.number_of_edges()
for i in range(20):
    R=U.copy(); nx.double_edge_swap(R,nswap=R.number_of_edges()*10,max_tries=10**6,seed=i)
    D=nx.DiGraph(); D.add_nodes_from(R)
    for u,v in R.edges:
        if rng.random()<recip: D.add_edge(u,v); D.add_edge(v,u)
        elif rng.random()<.5: D.add_edge(u,v)
        else: D.add_edge(v,u)
    res.append(run(D))
print('degree-preserving random rewiring, 20 runs (mean, min-max):')
for k in real: 
    v=[r[k] for r in res]; print(f'  {k:22s} real {real[k]:.2f}  null {st.mean(v):.2f} ({min(v):.2f}-{max(v):.2f})')
# null 2: pure star + sparse random edges, same n and m
res=[]
for i in range(20):
    r=random.Random(i); ns=list(DG.nodes); hub=ns[0]; S=nx.Graph(); S.add_nodes_from(ns); S.add_edges_from((hub,x) for x in ns[1:156])
    for x in ns[156:]: S.add_edge(x, r.choice(ns[1:156]))
    while S.number_of_edges()<U.number_of_edges():
        a,b=r.sample(ns[1:],2); S.add_edge(a,b)
    D=nx.DiGraph(); D.add_nodes_from(S)
    for u,v in S.edges:
        if r.random()<recip: D.add_edge(u,v); D.add_edge(v,u)
        else: D.add_edge(u,v)
    res.append(run(D))
print('hub plus uniformly random edges, 20 runs:')
for k in real:
    v=[r[k] for r in res]; print(f'  {k:22s} real {real[k]:.2f}  null {st.mean(v):.2f} ({min(v):.2f}-{max(v):.2f})')
