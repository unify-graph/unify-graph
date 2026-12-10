// BFS Reach view.
// Classic script: shares one global scope with the other files in site/js,
// loaded in the order listed in index.html.

// ═══════════════════════════════════════════════════════════════
// BFS REACH — hop distance from the centre of the graph
// Nearly every entity is one hop away, so a ring drawing shows one
// crowded ring. The view is a count per hop plus a table of the
// entities that are NOT directly linked, with the entities they
// connect through.
// ═══════════════════════════════════════════════════════════════

function renderRadialBFS(target) {
  const dashboard = target || document.getElementById('dashboard');
  const hops = analysisData.hop_distance.from_epstein;
  const centreId = (hops.wave_0 || [])[0];
  const centre = entitiesData[centreId]?.name || centreId;
  const waves = [1, 2, 3, 4].map(h => ({ hop: h, ids: (hops['wave_' + h] || []).filter(shown) }));
  const direct = new Set(hops.wave_1 || []);
  const unreachable = (Array.isArray(hops.unreachable) ? hops.unreachable : []).filter(shown);
  const total = waves.reduce((n, w) => n + w.ids.length, 0) || 1;

  // Undirected neighbours, from the declared links
  const nbrs = {};
  graphData.links.forEach(l => {
    const s = l.source.id || l.source, t = l.target.id || l.target;
    (nbrs[s] = nbrs[s] || new Set()).add(t);
    (nbrs[t] = nbrs[t] || new Set()).add(s);
  });
  const far = waves.filter(w => w.hop >= 2).flatMap(w => w.ids.map(id => ({ id, hop: w.hop })))
    .sort((a, b) => a.hop - b.hop || (entitiesData[a.id]?.name || a.id).localeCompare(entitiesData[b.id]?.name || b.id));

  dashboard.innerHTML = `
    <h2 style="margin-bottom:4px;color:#6ea8fe">BFS Reach — hops from ${esc(centre)}</h2>
    <p style="margin-bottom:12px;color:#888">The graph was collected outward from one entity, so almost everything is one hop from it. The entities worth a look are the ones that are not: they are linked only through someone else. ${undocNote()}</p>
    <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:8px;margin-bottom:16px">
      ${waves.filter(w => w.ids.length).map(w => `
        <div style="background:#12121a;border:1px solid #2a2a3a;padding:10px;border-radius:4px">
          <div style="color:#888;font-size:10px">HOP ${w.hop}</div>
          <div style="color:${w.hop === 1 ? '#6ea8fe' : '#f0ad4e'};font-size:20px;font-weight:600">${w.ids.length}</div>
          <div style="background:#1a1a2a;border-radius:2px;height:6px;margin-top:6px"><div style="background:${w.hop === 1 ? '#6ea8fe' : '#f0ad4e'};height:100%;border-radius:2px;width:${Math.max(1, Math.round(w.ids.length / total * 100))}%"></div></div>
        </div>`).join('')}
      ${unreachable.length ? `<div style="background:#12121a;border:1px solid #2a2a3a;padding:10px;border-radius:4px"><div style="color:#888;font-size:10px">NOT REACHABLE</div><div style="color:#f85149;font-size:20px;font-weight:600">${unreachable.length}</div></div>` : ''}
    </div>
    <h3 style="color:#6ea8fe;margin-bottom:8px;font-size:13px">Not directly linked to ${esc(centre)} (${far.length})</h3>
    ${far.length ? `<table><thead><tr><th>Entity</th><th>Cluster</th><th>Hops</th><th>Connected through</th></tr></thead><tbody>
      ${far.map(({ id, hop }) => {
        const n = graphData._nodeMap[id] || {};
        const via = [...(nbrs[id] || [])].filter(x => (hop === 2 ? direct.has(x) : true) && shown(x)).sort();
        return `<tr class="clickable ${undocRow(id)}" onclick="switchToGraphAndSelect('${esc(id)}')">
          <td><strong>${esc(n.name || id)}</strong></td>
          <td><span class="badge badge-cluster cluster-${esc(n.cluster || '')}">${esc(n.cluster || '')}</span></td>
          <td>${hop}</td>
          <td>${via.map(v => entityBadge(v)).join(' ') || '<span style="color:#666">none shown</span>'}</td>
        </tr>`;
      }).join('')}
    </tbody></table>` : '<p style="color:#888">Every entity shown is directly linked.</p>'}
  `;
}
