// Evidence Gaps view.
// Classic script: shares one global scope with the other files in site/js,
// loaded in the order listed in index.html.

// ═══════════════════════════════════════════════════════════════
// EVIDENCE GAP SCATTER — "Your API found them, nobody documented them"
// X = corpus mentions (from DugganUSA API), Y = evidence count
// ═══════════════════════════════════════════════════════════════

function renderGapScatter() {
  const dashboard = document.getElementById('dashboard');
  const visible = graphData.nodes.filter(n => shown(n.id));
  const noEvidence = visible.filter(n => !n.has_evidence).length;
  const withEvidence = visible.filter(n => n.has_evidence).length;

  dashboard.innerHTML = `
    <h2 style="margin-bottom:4px;color:#f85149">Evidence Gaps — Corpus Presence vs. Citations</h2>
    <p style="margin-bottom:4px;color:#888">X = mentions in the DugganUSA search corpus. Y = evidence citations (registered or not). Dot size = connection degree. ${undocNote()}</p>
    <p style="margin-bottom:12px;color:#666;font-size:11px">
      <span style="color:#f85149;font-weight:600">${noEvidence}</span> below the line (no citations) vs.
      <span style="color:#4caf50;font-weight:600">${withEvidence}</span> above (cited).
      Cited is not documented: a citation counts as documentation only when its ID resolves to a registered document.
      High-mention entities low on the chart are the best candidates for evidence linking — the corpus already found them.
    </p>
    <div id="scatter-container" style="width:100%;height:calc(100vh - 180px);position:relative"></div>
  `;

  const container = document.getElementById('scatter-container');
  requestAnimationFrame(() => _renderScatter(container));
}

function _renderScatter(container) {
  const width = Math.max(300, container.clientWidth);
  const height = Math.max(200, container.clientHeight);
  const margin = {top: 30, right: 30, bottom: 50, left: 60};
  const innerW = width - margin.left - margin.right;
  const innerH = height - margin.top - margin.bottom;

  // Prepare data — jitter y=0 entities slightly for visibility
  const rng = d3.randomNormal(0, 0.15);
  const dots = graphData.nodes.filter(n => shown(n.id)).map(n => ({
    ...n,
    total_degree: n.degree,
    jitteredEvidence: n.evidence_count > 0 ? n.evidence_count : Math.min(0, rng()),
  }));

  const maxMentions = d3.max(dots, d => d.mention_count) || 1;
  const maxEvidence = d3.max(dots, d => d.evidence_count) || 1;

  // Scales
  const x = d3.scaleSymlog()
    .domain([0, maxMentions])
    .range([0, innerW]);

  const y = d3.scaleLinear()
    .domain([-0.8, Math.max(maxEvidence, 1) + 0.8])
    .range([innerH, 0]);

  const r = d3.scaleSqrt()
    .domain([0, d3.max(dots, d => d.total_degree)])
    .range([3, 18]);

  const svg = d3.select('#scatter-container').append('svg')
    .attr('width', width).attr('height', height);

  const g = svg.append('g')
    .attr('transform', `translate(${margin.left},${margin.top})`);

  // Danger zone background (below evidence line)
  g.append('rect')
    .attr('x', 0).attr('y', y(0.4))
    .attr('width', innerW).attr('height', innerH - y(0.4))
    .attr('fill', '#1a0a0a').attr('opacity', 0.4);

  // Safe zone label
  g.append('text')
    .attr('x', innerW - 8).attr('y', y(maxEvidence) + 14)
    .attr('text-anchor', 'end')
    .attr('fill', '#4caf50').attr('font-size', '10px').attr('opacity', 0.7)
    .text('CITED');

  // Danger zone label
  g.append('text')
    .attr('x', innerW - 8).attr('y', y(-0.6))
    .attr('text-anchor', 'end')
    .attr('fill', '#f85149').attr('font-size', '10px').attr('opacity', 0.7)
    .text('NO CITATIONS');

  // Threshold line
  g.append('line')
    .attr('x1', 0).attr('x2', innerW)
    .attr('y1', y(0.4)).attr('y2', y(0.4))
    .attr('stroke', '#f85149').attr('stroke-dasharray', '6,4').attr('opacity', 0.5);

  // Axes
  const xAxis = d3.axisBottom(x)
    .tickValues([0, 10, 100, 1000, 5000].filter(v => v <= maxMentions))
    .tickFormat(d => d >= 1000 ? (d/1000)+'k' : d);
  g.append('g')
    .attr('transform', `translate(0,${innerH})`)
    .call(xAxis)
    .selectAll('text,line,path').attr('stroke', '#444').attr('fill', '#666');

  const yAxis = d3.axisLeft(y).tickValues([0, 1, 2, 3, 4, 5].filter(v => v <= maxEvidence));
  g.append('g')
    .call(yAxis)
    .selectAll('text,line,path').attr('stroke', '#444').attr('fill', '#666');

  // Axis labels
  g.append('text')
    .attr('x', innerW / 2).attr('y', innerH + 40)
    .attr('text-anchor', 'middle').attr('fill', '#888').attr('font-size', '11px')
    .text('Corpus mentions (DugganUSA API) →');

  g.append('text')
    .attr('transform', 'rotate(-90)')
    .attr('x', -innerH / 2).attr('y', -45)
    .attr('text-anchor', 'middle').attr('fill', '#888').attr('font-size', '11px')
    .text('↑ Evidence citations');

  // Tooltip
  const tip = d3.select('#scatter-container').append('div')
    .attr('class', 'tooltip').style('display', 'none');

  // Dots
  g.selectAll('circle.dot')
    .data(dots.sort((a, b) => b.total_degree - a.total_degree))
    .join('circle')
    .attr('class', 'dot')
    .attr('cx', d => x(d.mention_count))
    .attr('cy', d => y(d.jitteredEvidence))
    .attr('r', d => r(d.total_degree))
    .attr('fill', d => CLUSTER_COLORS[d.cluster] || '#636e72')
    .attr('fill-opacity', d => d.has_evidence ? 0.85 : 0.3)
    .attr('stroke', d => d.has_evidence ? '#4caf50' : (d.gap_count >= 3 ? '#f85149' : '#555'))
    .attr('stroke-width', d => d.has_evidence ? 2 : 1)
    .classed('undoc-mark', isUndoc)
    .attr('cursor', 'pointer')
    .on('click', (e, d) => switchToGraphAndSelect(d.id))
    .on('mouseover', (e, d) => {
      tip.style('display', 'block')
        .style('left', (e.offsetX + 14) + 'px').style('top', (e.offsetY - 14) + 'px')
        .html(`<strong>${esc(d.name)}</strong> [${d.cluster}]<br>
          ${fmtMentions(d.mention_count)} corpus mentions<br>
          ${d.evidence_count} evidence citations<br>
          ${d.total_degree} connections / ${d.gap_count} gaps
          ${isUndoc(d) ? '<br><em>No registered document yet</em>' : ''}`);
    })
    .on('mouseout', () => tip.style('display', 'none'));

  // Label high-mention zero-evidence entities (the story)
  const labelDots = dots
    .filter(d => (d.mention_count >= 500 && !d.has_evidence) || d.has_evidence)
    .sort((a, b) => b.mention_count - a.mention_count)
    .slice(0, 20);

  g.selectAll('text.label')
    .data(labelDots)
    .join('text')
    .attr('class', 'label')
    .attr('x', d => x(d.mention_count) + r(d.total_degree) + 4)
    .attr('y', d => y(d.jitteredEvidence) + 3)
    .attr('fill', d => d.has_evidence ? '#4caf50' : '#f85149')
    .attr('font-size', '9px')
    .attr('opacity', 0.8)
    .text(d => d.name);
}
