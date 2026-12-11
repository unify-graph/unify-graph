import json, sys, random, itertools, statistics as st
import networkx as nx
D=sys.argv[1]
g=json.load(open(D+'/graph.json')); a=json.load(open(D+'/analysis.json')); nxj=json.load(open(D+'/networkx.json'))
nodes={n['id']:n for n in g['nodes']}
G=nx.Graph(); G.add_nodes_from(nodes)
DG=nx.DiGraph(); DG.add_nodes_from(nodes)
for l in g['links']:
    G.add_edge(l['source'],l['target']); DG.add_edge(l['source'],l['target'])
print('nodes',G.number_of_nodes(),'undirected edges',G.number_of_edges(),'directed links',len(g['links']))
oneway=sum(1 for u,v in G.edges if not (DG.has_edge(u,v) and DG.has_edge(v,u)))
print('one-way undirected pairs',oneway, f'{oneway/G.number_of_edges():.0%}')
deg=dict(G.degree()); e='epstein'
print('epstein degree',deg[e],'share of edges touching epstein',f'{deg[e]/G.number_of_edges():.0%}')
print('degree==1 nodes',sum(1 for d in deg.values() if d==1),'degree<=2',sum(1 for d in deg.values() if d<=2), 'median degree',st.median(deg.values()))
hops=nx.single_source_shortest_path_length(G,e); from collections import Counter
print('hop dist',dict(Counter(hops.values())))
# CUE hop parity
hd=a['hop_distance']['from_epstein']; cue_h={}
for k in ['wave_0','wave_1','wave_2','wave_3','wave_4']:
    v=hd[k]; ids=v if isinstance(v,list) else v.get('entities',v)
    for x in ids: cue_h[x if isinstance(x,str) else x.get('entity',x.get('id'))]=int(k[-1])
print('hop parity mismatches',sum(1 for n in nodes if cue_h.get(n)!=hops.get(n)), 'of', len(nodes))
# without epstein
H=G.copy(); H.remove_node(e)
comps=sorted((len(c) for c in nx.connected_components(H)),reverse=True)
print('without epstein: components',len(comps),'largest',comps[0],'isolates',comps.count(1))
# sole connectors: does removal disconnect the cluster pair?
cl={n:nodes[n]['cluster'] for n in nodes}
pairs=a['sole_connectors']['pairs']; disc=0; disc_noE=0; rev_exists=0; und_sole=0
bridge_und={}
for u,v in G.edges:
    if cl[u]!=cl[v]:
        key=frozenset((cl[u],cl[v])); bridge_und.setdefault(key,set()).update([u,v])
for p in pairs:
    A,B=p['pair'].split('|'); ent=p['entity']
    K=G.copy(); K.remove_node(ent)
    As=[n for n in K if cl[n]==A]; Bs=[n for n in K if cl[n]==B]
    conn=any(nx.has_path(K,x,y) for x in As for y in Bs) if As and Bs else None
    if conn is False: disc+=1
    # direct cross-cluster edges remaining between A and B
    direct=[(x,y) for x,y in K.edges if {cl[x],cl[y]}=={A,B}]
    if not direct: und_sole+=1
print('sole-connector pairs',len(pairs),'| removal truly disconnects clusters:',disc,'| removal removes all DIRECT A-B edges:',und_sole)
# victims / types in exposure cascades
tcount=Counter()
for k,c in a['exposure_cascades'].items():
    ids=c['wave_1']+c['wave_2']
    tc=Counter(t for i in ids for t in nodes[i].get('types',[]))
    print('cascade',k,'w1',len(c['wave_1']),'w2',len(c['wave_2']),'of',len(nodes)-1,'types:',dict(tc))
# mention cap
mc=[n.get('mention_count') for n in g['nodes'] if n.get('mention_count') is not None]
print('mention_count: n',len(mc),'max',max(mc),'==1000:',mc.count(1000),'>1000:',sum(1 for m in mc if m>1000))
# clustering coeff trivia: CC==0 & deg 2
cc=nx.clustering(G)
print('CC==0 & degree>=2:',sum(1 for n in G if cc[n]==0 and deg[n]>=2),'of which degree==2:',sum(1 for n in G if cc[n]==0 and deg[n]==2))
# stability: drop 10% edges, 200 runs
bt=nx.betweenness_centrality(G); pr=nx.pagerank(DG)
def top(d,k=10,ex=(e,)): return [n for n,_ in sorted(d.items(),key=lambda x:-x[1]) if n not in ex][:k]
tb=top(bt); tp=top(pr); print('top10 betweenness excl. epstein values', [round(bt[n],4) for n in tb])
rng=random.Random(0); ob=[];op=[]; E=list(G.edges)
for i in range(200):
    drop=set(rng.sample(E,len(E)//10)); K=G.copy(); K.remove_edges_from(drop)
    KD=DG.copy(); KD.remove_edges_from([(u,v) for u,v in drop]+[(v,u) for u,v in drop])
    ob.append(len(set(tb)&set(top(nx.betweenness_centrality(K))))); op.append(len(set(tp)&set(top(nx.pagerank(KD)))))
print('10% edge-drop, top-10 overlap (excl epstein): betweenness mean',st.mean(ob),'min',min(ob),'| pagerank mean',st.mean(op),'min',min(op))
# direction artifact: pagerank directed vs symmetrized
prs=nx.pagerank(G); print('pagerank top10 overlap directed vs undirected', len(set(tp)&set(top(prs))))
# rank change pagerank
import scipy.stats as ss
ns=[n for n in nodes if n!=e]
print('spearman PR directed vs undirected',round(ss.spearmanr([pr[n] for n in ns],[prs[n] for n in ns]).statistic,3))
print('spearman degree vs betweenness',round(ss.spearmanr([deg[n] for n in ns],[bt[n] for n in ns]).statistic,3),'| degree vs PR(und)',round(ss.spearmanr([deg[n] for n in ns],[prs[n] for n in ns]).statistic,3))
# communities
from networkx.algorithms.community import greedy_modularity_communities, modularity, louvain_communities
cm=greedy_modularity_communities(G); print('greedy communities',len(cm),'sizes',sorted(map(len,cm),reverse=True),'Q',round(modularity(G,cm),3))
manual={}; [manual.setdefault(cl[n],set()).add(n) for n in nodes]; print('manual clusters',len(manual),'Q',round(modularity(G,manual.values()),3))
ls=[len(louvain_communities(G,seed=s)) for s in range(20)]; print('louvain community count over 20 seeds',min(ls),max(ls))
cmH=greedy_modularity_communities(H); print('greedy w/o epstein: communities',len(cmH),'Q',round(modularity(H,cmH),3))
# bottleneck score vs inbound
b=a['structural']['bottleneck']; print('bottleneck keys',list(b[0]))
print('spearman bottleneck score vs undirected degree',round(ss.spearmanr([x['score'] for x in b],[deg[x['entity']] for x in b]).statistic,3), '| n',len(b))
sg=nxj['structural_signatures']; print('signature keys',list(sg))
for k in ['assortativity','transitivity','small_world','centralization','core_periphery']:
    print(k, {kk:(vv if not isinstance(vv,(list,dict)) else '...') for kk,vv in sg[k].items()})
for k in list(sg)[8:]: print(k, json.dumps(sg[k])[:600])
