// Structural view.
// Classic script: shares one global scope with the other files in site/js,
// loaded in the order listed in index.html.

// ═══════════════════════════════════════════════════════════════
// STRUCTURAL ANALYSIS — pure topology derivations
// Clustering coefficient, power asymmetry, cluster density,
// bridge redundancy, cascading orphans, cluster affinity.
// ═══════════════════════════════════════════════════════════════

// The tab to open; Sole Connectors and Reach used to be views of their own,
// and links to #view=bridges and #view=radial land on their tabs.
let structuralTab = 'bridges';

function renderStructural() {
  const dashboard = document.getElementById('dashboard');
  const st = analysisData.structural;
  const shownNodes = graphData.nodes.filter(n => shown(n.id));

  // Pre-sort data for each section
  const byCC = [...shownNodes].filter(n => n.degree >= 2)
    .sort((a, b) => a.clustering_coeff - b.clustering_coeff);
  const allOrphans = [...st.cascading_orphans].sort((a, b) => b.orphan_count - a.orphan_count);
  const orphans = allOrphans.filter(o => shown(o.entity));
  const densities = Object.entries(st.cluster_density)
    .sort((a, b) => b[1].density_pct - a[1].density_pct);
  const pairs = Object.entries(st.cluster_pair_bridges);
  const spofCount = pairs.filter(([, v]) => v.is_single).length;
  const fragileCount = pairs.filter(([, v]) => v.is_pair).length;
  const healthyCount = pairs.filter(([, v]) => !v.is_single && !v.is_pair).length;

  dashboard.innerHTML = `
    <h2 style="margin-bottom:4px;color:#6ea8fe">Structural Analysis</h2>
    <p style="margin-bottom:12px;color:#888">Measures of the graph's shape only: who is linked to whom, ignoring what the links are. Most are computed in CUE at export time; the betweenness ranking and the Signatures tab come from NetworkX. They describe this dataset and how it was collected, not the people in it.
      ${undocCaveat()} ${undocNote()}</p>

    <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(180px,1fr));gap:8px;margin-bottom:16px">
      <div style="background:#12121a;border:1px solid #2a2a3a;padding:10px;border-radius:4px">
        <div style="color:#888;font-size:10px">STRUCTURAL HOLES</div>
        <div style="color:#f0ad4e;font-size:20px;font-weight:600">${graphData.nodes.filter(n => n.clustering_coeff === 0 && n.degree >= 2).length}</div>
        <div style="color:#666;font-size:10px">clustering coeff = 0%, degree 2+</div>
      </div>
      <div style="background:#12121a;border:1px solid #2a2a3a;padding:10px;border-radius:4px">
        <div style="color:#888;font-size:10px">BRIDGE REDUNDANCY</div>
        <div style="color:#f85149;font-size:20px;font-weight:600">${spofCount} / ${fragileCount} / ${healthyCount}</div>
        <div style="color:#666;font-size:10px">pairs linked by 1 / 2 / 3+ entities</div>
      </div>
      <div style="background:#12121a;border:1px solid #2a2a3a;padding:10px;border-radius:4px">
        <div style="color:#888;font-size:10px">MOST DEPENDANTS</div>
        <div style="color:#f85149;font-size:20px;font-weight:600">${allOrphans.length > 0 ? allOrphans[0].orphan_count : 0}</div>
        <div style="color:#666;font-size:10px">entities whose only link is to one entity</div>
      </div>
      <div style="background:#12121a;border:1px solid #2a2a3a;padding:10px;border-radius:4px">
        <div style="color:#888;font-size:10px">LOW AFFINITY</div>
        <div style="color:#f0ad4e;font-size:20px;font-weight:600">${st.low_affinity.length}</div>
        <div style="color:#666;font-size:10px">entities &lt;30% in declared cluster</div>
      </div>
      <div style="background:#12121a;border:1px solid #2a2a3a;padding:10px;border-radius:4px">
        <div style="color:#888;font-size:10px">EVIDENCE FRAGILITY</div>
        <div style="color:#f0ad4e;font-size:20px;font-weight:600">${graphData.nodes.filter(n => n.evidence_fragility).length}</div>
        <div style="color:#666;font-size:10px">entities with exactly 1 evidence doc</div>
      </div>
    </div>

    <div id="structural-tabs" style="display:flex;gap:4px;margin-bottom:12px;flex-wrap:wrap">
      <button class="dash-filter" data-stab="bridges">Sole Connectors</button>
      <button class="dash-filter" data-stab="reach">Reach</button>
      <button class="dash-filter" data-stab="holes">Structural Holes</button>
      <button class="dash-filter" data-stab="density">Cluster Density</button>
      <button class="dash-filter" data-stab="redundancy">Bridge Redundancy</button>
      <button class="dash-filter" data-stab="orphans">Dependants</button>
      <button class="dash-filter" data-stab="affinity">Cluster Affinity</button>
      <button class="dash-filter" data-stab="bottleneck">Betweenness</button>
      <button class="dash-filter" data-stab="signatures">Signatures</button>
    </div>
    <div id="structural-content"></div>
  `;

  const content = document.getElementById('structural-content');

  function showTab(tab) {
    dashboard.querySelectorAll('#structural-tabs .dash-filter').forEach(b => b.classList.toggle('active', b.dataset.stab === tab));

    structuralTab = tab;
    if (tab === 'bridges') {
      renderBridges(content);
    } else if (tab === 'reach') {
      renderRadialBFS(content);
    } else if (tab === 'holes') {
      content.innerHTML = `
        <p style="color:#888;margin-bottom:8px;font-size:11px">Clustering coefficient = % of your neighbor pairs that are also connected to each other. CC=0% with two or more neighbours is a <strong style="color:#f0ad4e">structural hole</strong>: none of the entity's neighbours are linked to each other. With two neighbours the value can only be 0% or 100%.</p>
        <table><thead><tr>
          <th>Entity</th><th>Cluster</th><th>CC%</th><th>Degree</th><th>Bridges</th><th>Gaps</th>
        </tr></thead><tbody>
          ${byCC.map(n => `
            <tr class="clickable ${undocRow(n.id)}" onclick="switchToGraphAndSelect('${esc(n.id)}')">
              <td><strong>${esc(n.name)}</strong></td>
              <td><span class="badge badge-cluster cluster-${esc(n.cluster)}">${esc(n.cluster)}</span></td>
              <td style="color:${n.clustering_coeff === 0 ? '#f0ad4e' : n.clustering_coeff < 30 ? '#c8c8d0' : '#4caf50'}">${Math.round(n.clustering_coeff)}%</td>
              <td>${n.degree}</td>
              <td>${n.bridge_count}</td>
              <td>${n.gap_count}</td>
            </tr>
          `).join('')}
        </tbody></table>
      `;
    } else if (tab === 'density') {
      content.innerHTML = `
        <p style="color:#888;margin-bottom:8px;font-size:11px">Internal edge density per cluster. High density = entities actually interact with each other. Zero density = they share a label but are structurally isolated from each other.</p>
        <table><thead><tr>
          <th>Cluster</th><th>Density</th><th>Internal Edges</th><th>Possible Edges</th><th>Members</th><th style="width:200px">Bar</th>
        </tr></thead><tbody>
          ${densities.map(([c, v]) => `
            <tr>
              <td><span class="badge badge-cluster cluster-${esc(c)}">${esc(c)}</span></td>
              <td style="color:${v.density_pct === 0 ? '#f85149' : v.density_pct < 15 ? '#f0ad4e' : '#4caf50'}">${Math.round(v.density_pct)}%</td>
              <td>${v.internal_edges}</td>
              <td>${v.possible_edges}</td>
              <td>${v.members}</td>
              <td><div style="background:#2a2a3a;border-radius:2px;height:12px"><div style="background:${CLUSTER_COLORS[c] || '#636e72'};height:100%;width:${Math.min(100, v.density_pct)}%;border-radius:2px"></div></div></td>
            </tr>
          `).join('')}
        </tbody></table>
      `;
    } else if (tab === 'redundancy') {
      const sorted = [...pairs].sort((a, b) => a[1].bridge_count - b[1].bridge_count);
      content.innerHTML = `
        <p style="color:#888;margin-bottom:8px;font-size:11px">For each ordered cluster pair, how many entities of the first cluster have a direct link to the second: <span style="color:#f85149">one</span>, <span style="color:#f0ad4e">two</span>, or <span style="color:#4caf50">three or more</span>. A pair with one is not a cut: the clusters usually stay connected through other paths.</p>
        <table><thead><tr>
          <th>Cluster Pair</th><th>Bridges</th><th>Status</th><th>Bridge Entities</th>
        </tr></thead><tbody>
          ${sorted.map(([pair, v]) => {
            const [c1, c2] = pair.split('|');
            const status = v.is_single ? 'One' : v.is_pair ? 'Two' : 'Three+';
            const color = v.is_single ? '#f85149' : v.is_pair ? '#f0ad4e' : '#4caf50';
            return `
              <tr>
                <td><span class="badge badge-cluster cluster-${esc(c1)}">${esc(c1)}</span> → <span class="badge badge-cluster cluster-${esc(c2)}">${esc(c2)}</span></td>
                <td style="color:${color};font-weight:600">${v.bridge_count}</td>
                <td style="color:${color}">${status}</td>
                <td>${v.bridge_entities.map(e => entityBadge(e)).join(' ')}</td>
              </tr>
            `;
          }).join('')}
        </tbody></table>
      `;
    } else if (tab === 'orphans') {
      content.innerHTML = `
        <p style="color:#888;margin-bottom:8px;font-size:11px">Entities whose only recorded link is to the entity shown. If that one link is wrong or missing, they have no other connection in the graph. Links are counted in both directions.</p>
        ${orphans.map(o => `
          <div style="margin-bottom:12px;padding:10px;background:#12121a;border:1px solid #2a2a3a;border-radius:4px">
            <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:6px">
              <strong style="color:#e8e8f0;cursor:pointer" onclick="switchToGraphAndSelect('${esc(o.entity)}')">${esc(o.name)}</strong>
              <span class="badge badge-cluster cluster-${esc(o.cluster)}">${esc(o.cluster)}</span>
            </div>
            <div style="color:#f85149;margin-bottom:4px">${o.orphan_count} entities would become orphans:</div>
            <div>${o.would_orphan.map(e => entityBadge(e)).join(' ')}</div>
          </div>
        `).join('')}
      `;
    } else if (tab === 'affinity') {
      content.innerHTML = `
        <p style="color:#888;margin-bottom:8px;font-size:11px">Cluster affinity = % of connections within declared cluster. Low affinity means an entity's connections don't match their label — either the cluster assignment is wrong, or the entity is a cross-cluster operator.</p>
        <table><thead><tr>
          <th>Entity</th><th>Declared Cluster</th><th>Affinity</th><th>In-Cluster / Total</th><th>Bridges To</th>
        </tr></thead><tbody>
          ${[...shownNodes].filter(n => n.connection_count >= 2).sort((a, b) => a.cluster_affinity - b.cluster_affinity).map(n => `
            <tr class="clickable ${undocRow(n.id)}" onclick="switchToGraphAndSelect('${esc(n.id)}')">
              <td><strong>${esc(n.name)}</strong></td>
              <td><span class="badge badge-cluster cluster-${esc(n.cluster)}">${esc(n.cluster)}</span></td>
              <td style="color:${n.cluster_affinity === 0 ? '#f85149' : n.cluster_affinity < 30 ? '#f0ad4e' : '#4caf50'}">${Math.round(n.cluster_affinity)}%</td>
              <td>${Math.round(n.cluster_affinity * n.connection_count / 100)} / ${n.connection_count}</td>
              <td>${n.bridge_clusters.map(c => `<span class="badge badge-cluster cluster-${esc(c)}">${esc(c)}</span>`).join('')}</td>
            </tr>
          `).join('')}
        </tbody></table>
      `;
    } else if (tab === 'bottleneck') {
      const res = st.resilience || {};
      const counts = {};
      (st.bottleneck || []).forEach(b => counts[b.entity] = b);
      const nxNodes = networkxData?.nodes || {};
      const hub = networkxData?.meta?.hub;
      const rows = shownNodes.filter(n => n.id !== hub && nxNodes[n.id]?.betweenness_rank)
        .map(n => ({ n, x: nxNodes[n.id], c: counts[n.id] || {} }))
        .sort((a, b) => a.x.betweenness_rank - b.x.betweenness_rank || a.n.name.localeCompare(b.n.name))
        .slice(0, 40);
      const singlePct = res.total_cluster_pairs > 0 ? Math.round((res.single_pairs / res.total_cluster_pairs) * 100) : 0;
      content.innerHTML = `
        <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(140px,1fr));gap:8px;margin-bottom:12px">
          <div style="background:#12121a;border:1px solid #2a2a3a;padding:10px;border-radius:4px">
            <div style="color:#888;font-size:10px">PAIRS LINKED BY ONE ENTITY</div>
            <div style="color:#f0ad4e;font-size:18px;font-weight:600">${res.single_pairs || 0}/${res.total_cluster_pairs || 0}</div>
            <div style="color:#888;font-size:11px">${singlePct}%</div>
          </div>
          <div style="background:#12121a;border:1px solid #2a2a3a;padding:10px;border-radius:4px">
            <div style="color:#888;font-size:10px">ENTITIES WITH DEPENDANTS</div>
            <div style="color:#f0ad4e;font-size:18px;font-weight:600">${res.entities_with_cascade || 0}</div>
            <div style="color:#666;font-size:10px">some entity's only link is to them</div>
          </div>
          <div style="background:#12121a;border:1px solid #2a2a3a;padding:10px;border-radius:4px">
            <div style="color:#888;font-size:10px">HUB</div>
            <div style="color:#6ea8fe;font-size:14px;font-weight:600">${esc(entitiesData[hub]?.name || hub || '?')}</div>
            <div style="color:#666;font-size:10px">removed before ranking</div>
          </div>
        </div>
        <p style="color:#888;margin-bottom:8px;font-size:11px"><strong style="color:#e8e8f0">Betweenness with the hub removed.</strong> The graph was collected outward from one entity, which sits on almost every shortest path, so it is taken out before ranking. The range shows where each rank falls when ${Math.round((networkxData?.meta?.rank_drop_fraction || 0) * 100)}% of links are dropped at random, ${networkxData?.meta?.rank_resamples || '?'} times (5th to 95th percentile). A wide range means the rank depends on a few links. Top 40 shown. There is no composite score.</p>
        <table><thead><tr>
          <th>Rank</th><th>Range</th><th>Entity</th><th>Cluster</th><th>Betweenness</th><th>Degree</th><th title="Cluster pairs where this is the only entity of its cluster with a direct link">Sole pairs</th><th title="Entities whose only link is to this one, and entities left with no link after those">Dependants</th>
        </tr></thead><tbody>
          ${rows.map(({ n, x, c }) => `
            <tr class="clickable ${undocRow(n.id)}" onclick="switchToGraphAndSelect('${esc(n.id)}')">
              <td style="color:#f0ad4e;font-weight:600">${x.betweenness_rank}</td>
              <td style="color:#888">${x.betweenness_rank_lo}–${x.betweenness_rank_hi}</td>
              <td><strong>${esc(n.name)}</strong></td>
              <td><span class="badge badge-cluster cluster-${esc(n.cluster)}">${esc(n.cluster)}</span></td>
              <td>${x.betweenness_no_hub.toFixed(4)}</td>
              <td>${n.degree}</td>
              <td>${c.sole_bridge || 0}</td>
              <td>${c.cascade_total || 0}</td>
            </tr>
          `).join('')}
        </tbody></table>
      `;
    } else if (tab === 'signatures') {
      const sig = networkxData?.structural_signatures;
      if (!sig) {
        content.innerHTML = '<p style="color:#888">Structural signatures not available. Run build.sh with NetworkX.</p>';
        return;
      }

      const brokers = (sig.broker_detection?.top_brokers || []).slice(0, 10);
      const core = sig.core_periphery?.core_members || [];

      content.innerHTML = `
        <p style="color:#888;margin-bottom:12px;font-size:11px">Whole-graph metrics computed with NetworkX. Values only: no pattern or type is inferred from them.</p>

        <h3 style="color:#6ea8fe;margin-bottom:8px;font-size:13px">Network Metrics</h3>
        <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:8px;margin-bottom:16px">
          <div style="background:#12121a;border:1px solid #2a2a3a;padding:10px;border-radius:4px">
            <div style="color:#888;font-size:10px">SMALL-WORLD σ</div>
            <div style="color:${sig.small_world?.is_small_world ? '#f85149' : '#4caf50'};font-size:18px;font-weight:600">${sig.small_world?.sigma?.toFixed(1) || '?'}</div>
            <div style="color:#666;font-size:10px">${sig.small_world?.is_small_world ? 'small-world confirmed (σ>1)' : 'not small-world'}</div>
          </div>
          <div style="background:#12121a;border:1px solid #2a2a3a;padding:10px;border-radius:4px">
            <div style="color:#888;font-size:10px">ASSORTATIVITY</div>
            <div style="color:${sig.assortativity?.coefficient < -0.1 ? '#f0ad4e' : '#4caf50'};font-size:18px;font-weight:600">${sig.assortativity?.coefficient?.toFixed(3) || '?'}</div>
          </div>
          <div style="background:#12121a;border:1px solid #2a2a3a;padding:10px;border-radius:4px">
            <div style="color:#888;font-size:10px">FREEMAN CENTRALIZATION</div>
            <div style="color:${sig.centralization?.freeman > 0.5 ? '#f85149' : '#f0ad4e'};font-size:18px;font-weight:600">${sig.centralization?.freeman?.toFixed(3) || '?'}</div>
          </div>
          <div style="background:#12121a;border:1px solid #2a2a3a;padding:10px;border-radius:4px">
            <div style="color:#888;font-size:10px">TRANSITIVITY</div>
            <div style="color:${sig.transitivity?.global < 0.15 ? '#f0ad4e' : '#4caf50'};font-size:18px;font-weight:600">${sig.transitivity?.global?.toFixed(4) || '?'}</div>
          </div>
          <div style="background:#12121a;border:1px solid #2a2a3a;padding:10px;border-radius:4px">
            <div style="color:#888;font-size:10px">MODULARITY</div>
            <div style="color:${sig.modularity?.value > 0.4 ? '#f85149' : '#f0ad4e'};font-size:18px;font-weight:600">${sig.modularity?.value?.toFixed(3) || '?'}</div>
            <div style="color:#666;font-size:10px">${sig.modularity?.num_communities || '?'} communities</div>
          </div>
        </div>

        <h3 style="color:#6ea8fe;margin-bottom:8px;font-size:13px">Betweenness to degree ratio</h3>
        <p style="color:#888;margin-bottom:8px;font-size:11px">Betweenness divided by degree. With one dominant hub, an entity with two or three connections can top this list on the strength of a single shortest path, so read the order as indicative only.</p>
        <table><thead><tr>
          <th>Entity</th><th>Ratio</th><th>Betweenness</th><th>Degree</th><th style="width:120px">Bar</th>
        </tr></thead><tbody>
          ${brokers.filter(b => shown(b.entity)).map(b => `
            <tr class="clickable ${undocRow(b.entity)}" onclick="switchToGraphAndSelect('${esc(b.entity)}')">
              <td><strong>${esc(entitiesData[b.entity]?.name || b.entity)}</strong></td>
              <td style="color:#f0ad4e;font-weight:600">${b.ratio.toFixed(3)}</td>
              <td>${b.betweenness.toFixed(4)}</td>
              <td>${b.degree}</td>
              <td><div style="background:#1a1a2a;border-radius:2px;height:12px"><div style="background:#f0ad4e;height:100%;width:${Math.min(100, Math.round(b.ratio / (brokers[0]?.ratio || 1) * 100))}%;border-radius:2px"></div></div></td>
            </tr>
          `).join('')}
        </tbody></table>

        <h3 style="color:#6ea8fe;margin:16px 0 8px;font-size:13px">Core Members (k-core = ${sig.core_periphery?.max_k_core || '?'})</h3>
        <p style="color:#888;margin-bottom:8px;font-size:11px">${core.length} entities in the ${sig.core_periphery?.max_k_core}-core (each connected to at least ${sig.core_periphery?.max_k_core} others in the core). Core density: ${Math.round((sig.core_periphery?.core_density || 0) * 100)}%. Periphery density: ${(sig.core_periphery?.periphery_density * 100)?.toFixed(1) || '?'}%.</p>
        <div style="display:flex;flex-wrap:wrap;gap:4px">
          ${core.map(id => entityBadge(id)).join('')}
        </div>
      `;
    }
  }

  // Tab click handlers
  dashboard.querySelectorAll('#structural-tabs .dash-filter').forEach(btn => {
    btn.addEventListener('click', () => showTab(btn.dataset.stab));
  });

  showTab(structuralTab);
}
