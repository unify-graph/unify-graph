import json,sys,collections
import networkx as nx
g=json.load(open(sys.argv[1]+'/graph.json'))
G=nx.Graph(); [G.add_edge(l['source'],l['target']) for l in g['links']]
h=[n for n in g['nodes'] if n['clustering_coeff']==0 and n['connection_count']+n['inbound_count']>=2]
print('UI structural holes',len(h),'true undirected degree distribution',dict(collections.Counter(G.degree(n['id']) for n in h)))
print('nodes where UI degree != true degree', sum(1 for n in g['nodes'] if n['connection_count']+n['inbound_count']!=G.degree(n['id'])),'of',len(g['nodes']))
print('node keys',sorted(g['nodes'][0].keys()))
