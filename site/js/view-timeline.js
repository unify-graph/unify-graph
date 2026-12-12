// Timeline view.
// Classic script: shares one global scope with the other files in site/js,
// loaded in the order listed in index.html.

// ═══════════════════════════════════════════════════════════════
// TIMELINE VIEW
// ═══════════════════════════════════════════════════════════════

function renderTimeline() {
  const dash = document.getElementById('dashboard');
  // The documents strip sits inside the scrolling box, above the bars, so the
  // two scroll together and share one year scale.
  dash.innerHTML = '<h2 style="margin-bottom:4px">Network Timeline</h2><p style="margin-bottom:12px">Entities with first and last appearance dates, against key events in the case. ' + undocNote() + '</p><div id="timeline-container" style="width:100%;overflow-x:auto;height:calc(100vh - 140px);overflow-y:auto"><div id="timeline-docs" style="margin-bottom:10px"></div></div>';

  const container = document.getElementById('timeline-container');
  const width = Math.max(720, container.clientWidth || 900);   // narrower than this the bars vanish; the view scrolls sideways

  // Parse dates from entities
  const parseDate = s => {
    if (!s) return null;
    if (s.length === 4) return new Date(+s, 0, 1);
    if (s.length === 7) return new Date(+s.slice(0,4), +s.slice(5,7)-1, 1);
    return new Date(s);
  };

  // Collect entities with temporal data
  const temporal = graphData.nodes.filter(n => {
    if (!shown(n.id)) return false;
    const ent = entitiesData?.[n.id];
    return ent?.first_appearance || ent?.last_appearance;
  }).map(n => {
    const ent = entitiesData[n.id];
    return {
      ...n,
      start: parseDate(ent.first_appearance),
      end: parseDate(ent.last_appearance),
      startLabel: ent.first_appearance || '',
      endLabel: ent.last_appearance || '',
    };
  }).filter(d => d.start).sort((a, b) => a.start - b.start);

  // Collect events
  const evts = Object.values(docsData || {});
  // Events from the events export (load from analysis data or inline)
  const events = [];
  // Parse events from entities.json metadata or known events
  const knownEvents = [
    {date: new Date(1973, 0), label: 'Epstein at Dalton School', type: 'other'},
    {date: new Date(1985, 0), label: 'Meets Wexner', type: 'financial'},
    {date: new Date(2005, 2), label: 'Palm Beach investigation', type: 'investigation'},
    {date: new Date(2008, 5), label: 'NPA deal / Florida plea', type: 'plea_deal'},
    {date: new Date(2018, 10), label: 'Miami Herald exposé', type: 'investigation'},
    {date: new Date(2019, 6, 6), label: 'Arrested by FBI (SDNY)', type: 'arrest'},
    {date: new Date(2019, 7, 10), label: 'Death at MCC', type: 'death'},
    {date: new Date(2020, 6, 2), label: 'Maxwell arrested', type: 'arrest'},
    {date: new Date(2021, 11, 29), label: 'Maxwell convicted', type: 'trial'},
    {date: new Date(2022, 1, 15), label: 'Andrew settles', type: 'civil_suit'},
    {date: new Date(2022, 1, 19), label: 'Brunel dies in prison', type: 'death'},
    {date: new Date(2026, 0), label: 'EFTA document release', type: 'investigation'},
  ];

  if (!temporal.length) {
    container.innerHTML = '<p style="color:#888;padding:40px">No entities with temporal data.</p>';
    return;
  }

  const rowHeight = 28;
  const marginLeft = 180;
  const marginTop = 60;
  const height = marginTop + temporal.length * rowHeight + 80;

  // Time scale, shared with the documents strip; it starts early enough for
  // the earliest dated document.
  const docYears = Object.values(docsData || {}).map(docYear).filter(Boolean);
  const minDate = new Date(Math.min(1970, Math.floor(Math.min(...docYears, 1970) / 5) * 5), 0);
  const maxDate = new Date(Math.max(2027, Math.max(...docYears, 2026) + 1), 0);
  const x = d3.scaleTime().domain([minDate, maxDate]).range([marginLeft, width - 40]);
  drawDocumentYears(document.getElementById('timeline-docs'), { width, left: marginLeft, x: y => x(new Date(y, 0, 1)) });

  const svg = d3.select('#timeline-container').append('svg')
    .attr('width', width).attr('height', height)
    .style('background', '#0a0a0f');

  // Time axis
  const xAxis = d3.axisTop(x).ticks(d3.timeYear.every(5)).tickFormat(d3.timeFormat('%Y'));
  svg.append('g')
    .attr('transform', `translate(0,${marginTop})`)
    .call(xAxis)
    .selectAll('text').attr('fill', '#888').attr('font-size', '10px');
  svg.selectAll('.domain, .tick line').attr('stroke', '#333');

  // Grid lines
  svg.append('g').selectAll('line')
    .data(x.ticks(d3.timeYear.every(5))).join('line')
    .attr('x1', d => x(d)).attr('x2', d => x(d))
    .attr('y1', marginTop).attr('y2', height - 20)
    .attr('stroke', '#1a1a22').attr('stroke-width', 0.5);

  // Event markers (vertical lines with labels)
  const eventColors = {
    arrest: '#e15759', death: '#b07aa1', investigation: '#4e79a7',
    plea_deal: '#f28e2b', trial: '#59a14f', civil_suit: '#edc948',
    financial: '#76b7b2', other: '#636e72'
  };

  svg.append('g').selectAll('line')
    .data(knownEvents).join('line')
    .attr('x1', d => x(d.date)).attr('x2', d => x(d.date))
    .attr('y1', marginTop + 5).attr('y2', height - 20)
    .attr('stroke', d => eventColors[d.type] || '#444')
    .attr('stroke-width', 1.5)
    .attr('stroke-dasharray', '4,4')
    .attr('opacity', 0.5);

  svg.append('g').selectAll('text')
    .data(knownEvents).join('text')
    .attr('x', d => x(d.date) + 3)
    .attr('y', marginTop + 16)
    .attr('fill', d => eventColors[d.type] || '#666')
    .attr('font-size', '8px')
    .attr('font-family', 'inherit')
    .attr('transform', d => `rotate(-35, ${x(d.date) + 3}, ${marginTop + 16})`)
    .text(d => d.label);

  // Entity timelines (horizontal bars)
  const rows = svg.append('g').selectAll('g')
    .data(temporal).join('g')
    .attr('transform', (d, i) => `translate(0,${marginTop + 40 + i * rowHeight})`);

  // Entity name labels
  rows.append('text')
    .attr('x', marginLeft - 8)
    .attr('y', rowHeight / 2 + 1)
    .attr('fill', d => CLUSTER_COLORS[d.cluster] || '#888')
    .attr('font-size', '10px')
    .attr('font-family', 'inherit')
    .attr('text-anchor', 'end')
    .text(d => d.name.length > 22 ? d.name.slice(0, 20) + '…' : d.name);

  // Timeline bars
  rows.append('rect')
    .attr('x', d => x(d.start))
    .attr('y', 4)
    .attr('width', d => {
      const endX = d.end ? x(d.end) : x(new Date());
      return Math.max(4, endX - x(d.start));
    })
    .attr('height', rowHeight - 10)
    .attr('rx', 3)
    .attr('fill', d => CLUSTER_COLORS[d.cluster] || '#636e72')
    .attr('opacity', d => d.documented ? 0.8 : 0.35)
    .attr('stroke', d => isUndoc(d) ? '#c8c8d0' : null)
    .classed('undoc-mark', isUndoc)
    .style('cursor', 'pointer')
    .on('click', (e, d) => { selectNode(d); e.stopPropagation(); });

  // Date labels on bars
  rows.append('text')
    .attr('x', d => x(d.start) + 4)
    .attr('y', rowHeight / 2 + 1)
    .attr('fill', '#fff')
    .attr('font-size', '8px')
    .attr('font-family', 'inherit')
    .attr('opacity', 0.7)
    .text(d => d.startLabel + (d.endLabel ? ' — ' + d.endLabel : ''));

  // Legend
  svg.append('text')
    .attr('x', marginLeft).attr('y', height - 5)
    .attr('fill', '#666').attr('font-size', '10px').attr('font-family', 'inherit')
    .text(`${temporal.length} entities with temporal data | ${knownEvents.length} key events | dashed, faded bar = undocumented`);
}

// A registered document's year, from `year` or `date`; null when it has neither.
function docYear(d) {
  const y = +(d.year || String(d.date || '').slice(0, 4));
  return y > 1900 ? y : null;
}

// Registered documents per year, for the documents that carry a date. Most
// do not, and the caption says how many. Also drawn by the Corpus view.
// The timeline passes its own width, left margin and year-to-pixel scale
// (`at.width`, `at.left`, `at.x`) so the
// strip lines up with the bars under it.
function drawDocumentYears(el, at) {
  const years = {};
  let dated = 0, total = 0;
  Object.values(docsData || {}).forEach(d => {
    total++;
    const y = docYear(d);
    if (y) { years[y] = (years[y] || 0) + 1; dated++; }
  });
  const ys = Object.keys(years).map(Number);
  if (!ys.length) return;
  const y0 = Math.min(...ys), y1 = Math.max(...ys), max = Math.max(...Object.values(years));
  const height = 86, base = height - 18;
  const width = at ? at.width : Math.max(720, el.clientWidth || 900);
  const left = at ? at.left : 150, right = 20;
  const x = at ? at.x : d3.scaleLinear().domain([y0, y1 + 1]).range([left, width - right]);
  const bw = Math.max(2, x(y0 + 1) - x(y0) - 1);
  el.innerHTML = `<div style="color:#888;font-size:11px;margin-bottom:2px">Registered documents by year: <span style="color:#6ea8fe;font-weight:600">${dated}</span> of ${total} carry a date. The rest are not on this chart.</div><div${at ? '' : ' style="overflow-x:auto"'}></div>`;
  const svg = d3.select(el.lastChild).append('svg').attr('width', width).attr('height', height)
    .attr('role', 'img').attr('aria-label', `Registered documents by year, ${y0} to ${y1}: ${dated} of ${total} documents carry a date.`);
  svg.append('g').selectAll('rect').data(ys).join('rect')
    .attr('x', y => x(y)).attr('width', bw)
    .attr('y', y => base - Math.max(2, years[y] / max * (base - 6))).attr('height', y => Math.max(2, years[y] / max * (base - 6)))
    .attr('fill', '#6ea8fe').attr('fill-opacity', 0.7)
    .append('title').text(y => `${y}: ${years[y]} document${years[y] === 1 ? '' : 's'}`);
  svg.append('g').selectAll('text').data(d3.range(Math.ceil(y0 / 5) * 5, y1 + 1, 5)).join('text')
    // On the timeline a year label sits at the year's start, like the axis under it.
    .attr('x', y => at ? x(y) : x(y) + bw / 2).attr('y', height - 4).attr('text-anchor', 'middle')
    .attr('fill', '#888').attr('font-size', '9px').attr('font-family', 'inherit').text(y => y);
  svg.append('text').attr('x', left - 8).attr('y', base - 2).attr('text-anchor', 'end')
    .attr('fill', '#888').attr('font-size', '10px').attr('font-family', 'inherit').text(`documents (max ${max})`);
}
