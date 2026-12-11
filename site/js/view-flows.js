// Money Flows view.
// Classic script: shares one global scope with the other files in site/js,
// loaded in the order listed in index.html.

// ═══════════════════════════════════════════════════════════════
// MONEY FLOWS — recorded payments, transfers, investments and
// settlements. Payers on the left, recipients on the right; an
// entity that both pays and receives appears on both sides, so a
// round trip draws without a loop. Amounts are strings in the data
// ("$158M+", "unknown"); they are parsed for ribbon width only and
// shown as written. Where the data records a flow under a stand-in
// entity (a settlement class, a fund, a regulator), `paid_to` names
// who was actually paid and the diagram shows that instead.
// ═══════════════════════════════════════════════════════════════

const FLOW_COLORS = { payment: '#f0ad4e', transfer: '#6ea8fe', settlement: '#d68fd6', investment: '#4ecdc4' };

function parseFlowAmount(s) {
  const m = /^\$\s*([\d.,]+)\s*([KMB])?\s*(\+)?$/i.exec(String(s || '').trim());
  if (!m) return null;
  const mult = { K: 1e3, M: 1e6, B: 1e9 }[(m[2] || '').toUpperCase()] || 1;
  return parseFloat(m[1].replace(/,/g, '')) * mult;
}

function renderFlows() {
  const dashboard = document.getElementById('dashboard');
  const noEvidence = new Set((reportData?.flow_evidence_gaps?.details || []).map(d => d.flow));
  const flows = Object.entries(flowsData || {})
    .map(([id, f]) => ({ id, ...f, value: parseFlowAmount(f.amount), evidenced: !noEvidence.has(id),
      destKey: f.paid_to ? 'paid_to:' + f.paid_to : f.destination }))
    .filter(f => shown(f.source) && shown(f.destination));
  const name = id => id.startsWith('paid_to:') ? id.slice(8) : (entitiesData[id]?.name || id);
  const stated = flows.filter(f => f.value > 0);
  const maxValue = d3.max(stated, f => f.value) || 1;
  flows.forEach(f => f.w = f.value > 0 ? Math.max(3, Math.sqrt(f.value / maxValue) * 44) : 2.5);

  dashboard.innerHTML = `
    <h2 style="margin-bottom:4px;color:#f0ad4e">Money Flows</h2>
    <p style="margin-bottom:12px;color:#888">Recorded payments, transfers, investments and settlements: who paid on the left, who received on the right. An entity that does both appears on both sides. Grey recipients are not entities in the graph: a settlement class, a fund or a regulator. A flow is a record that money moved; it is not a statement about why. ${undocNote()}</p>
    <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:8px;margin-bottom:12px">
      <div style="background:#12121a;border:1px solid #2a2a3a;padding:10px;border-radius:4px"><div style="color:#888;font-size:10px">FLOWS</div><div style="color:#6ea8fe;font-size:20px;font-weight:600">${flows.length}</div></div>
      <div style="background:#12121a;border:1px solid #2a2a3a;padding:10px;border-radius:4px"><div style="color:#888;font-size:10px">WITH A STATED AMOUNT</div><div style="color:#6ea8fe;font-size:20px;font-weight:600">${stated.length}</div></div>
      <div style="background:#12121a;border:1px solid #2a2a3a;padding:10px;border-radius:4px"><div style="color:#888;font-size:10px">CITING A DOCUMENT</div><div style="color:${flows.some(f => !f.evidenced) ? '#f0ad4e' : '#4caf50'};font-size:20px;font-weight:600">${flows.filter(f => f.evidenced).length}</div></div>
    </div>
    <p style="margin-bottom:6px;color:#666;font-size:11px">
      ${Object.entries(FLOW_COLORS).map(([t, c]) => `<span style="white-space:nowrap;margin-right:10px"><span style="display:inline-block;width:14px;height:4px;background:${c};vertical-align:middle;margin-right:4px"></span>${t}</span>`).join('')}
      <span style="white-space:nowrap;margin-right:10px">dashed = amount unknown or zero</span>
      <span style="white-space:nowrap">faint = cites no document</span>
      &middot; width grows with the square root of the amount, so small flows stay visible; “+” means at least.
    </p>
    <div id="flows-container" style="width:100%;overflow-x:auto;margin-bottom:16px"></div>
    <table><thead><tr><th>From</th><th>To</th><th>Amount</th><th>Type</th><th>When</th><th>Documents</th><th>Notes</th></tr></thead><tbody>
      ${[...flows].sort((a, b) => (b.value || 0) - (a.value || 0) || a.id.localeCompare(b.id)).map(f => `<tr>
        <td>${entityBadge(f.source)}</td><td style="white-space:normal">${f.paid_to ? esc(f.paid_to) + ' <span style="color:#666;font-size:10px">recorded under</span> ' + entityBadge(f.destination) : entityBadge(f.destination)}</td>
        <td style="font-weight:600">${esc(f.amount || '')}</td>
        <td><span style="color:${FLOW_COLORS[f.flow_type] || '#888'}">${esc(f.flow_type || '')}</span></td>
        <td>${esc(f.date || f.period || '')}</td>
        <td style="white-space:normal">${Object.keys(f.evidence || {}).map(esc).join(', ') || '<span style="color:#f0ad4e">none cited</span>'}</td>
        <td style="white-space:normal;color:#888;min-width:240px">${esc(f.notes || '')}</td>
      </tr>`).join('')}
    </tbody></table>
  `;
  if (!flows.length) return;

  // Layout: one stack of ribbons per entity on each side
  const container = document.getElementById('flows-container');
  const width = Math.max(640, container.clientWidth);
  const labelW = Math.min(210, width * 0.27), barW = 10, gap = 2, pad = 12, top = 8;
  const side = key => {
    const groups = d3.groups(flows, f => f[key]).map(([id, fs]) => ({
      id, fs: fs.sort((a, b) => b.w - a.w), h: d3.sum(fs, f => f.w) + gap * (fs.length - 1),
    })).sort((a, b) => b.h - a.h || name(a.id).localeCompare(name(b.id)));
    let y = top;
    groups.forEach(g => {
      g.y = y;
      let fy = y;
      g.fs.forEach(f => { f[key + 'Y'] = fy + f.w / 2; fy += f.w + gap; });
      y += Math.max(g.h, 14) + pad;
    });
    return { groups, height: y };
  };
  const left = side('source'), right = side('destKey');
  const height = Math.max(left.height, right.height) + 4;
  const x0 = labelW + barW, x1 = width - labelW - barW;

  const svg = d3.select(container).append('svg').attr('width', width).attr('height', height)
    .attr('role', 'img').attr('aria-label', `Money flows: ${flows.length} flows between payers and recipients. The table below lists each one.`);
  svg.append('g').selectAll('path').data(flows).join('path')
    .attr('d', f => `M${x0},${f.sourceY} C${(x0 + x1) / 2},${f.sourceY} ${(x0 + x1) / 2},${f.destKeyY} ${x1},${f.destKeyY}`)
    .attr('fill', 'none')
    .attr('stroke', f => FLOW_COLORS[f.flow_type] || '#888')
    .attr('stroke-width', f => f.w)
    .attr('stroke-opacity', f => f.evidenced ? 0.7 : 0.28)
    .attr('stroke-dasharray', f => f.value > 0 ? null : '5 4')
    .append('title').text(f => `${name(f.source)} → ${name(f.destKey)}: ${f.amount || 'unknown'} (${f.flow_type || 'flow'}${f.date || f.period ? ', ' + (f.date || f.period) : ''})${f.evidenced ? '' : ' — cites no document'}`);

  const drawSide = (groups, isLeft) => {
    const g = svg.append('g').selectAll('g').data(groups).join('g')
      .style('cursor', d => d.id.startsWith('paid_to:') ? 'default' : 'pointer')
      .on('click', (e, d) => { if (!d.id.startsWith('paid_to:')) switchToGraphAndSelect(d.id); });
    g.append('rect')
      .attr('x', isLeft ? labelW : x1).attr('y', d => d.y)
      .attr('width', barW).attr('height', d => Math.max(d.h, 3))
      .attr('fill', d => d.id.startsWith('paid_to:') ? '#888' : (CLUSTER_COLORS[graphData._nodeMap[d.id]?.cluster] || '#636e72'));
    g.append('text')
      .attr('x', isLeft ? labelW - 6 : x1 + barW + 6).attr('y', d => d.y + Math.max(d.h, 3) / 2)
      .attr('dy', '0.35em').attr('text-anchor', isLeft ? 'end' : 'start')
      .attr('fill', d => d.id.startsWith('paid_to:') ? '#999' : '#c8c8d0').attr('font-size', '11px').attr('font-family', 'inherit')
      .text(d => { const n = name(d.id), max = Math.floor(labelW / 6.8); return n.length > max ? n.slice(0, max - 1) + '…' : n; })
      .append('title').text(d => name(d.id));
  };
  drawSide(left.groups, true);
  drawSide(right.groups, false);
}
