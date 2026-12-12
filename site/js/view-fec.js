// FEC Contributions view.
// Classic script: shares one global scope with the other files in site/js,
// loaded in the order listed in index.html.

// ═══════════════════════════════════════════════════════════════
// FEC CONTRIBUTIONS — contributions by individuals in the FEC bulk
// data (SRC-026, ticket 77). The registry holds one document per
// person and two-year election cycle (FEC-<cycle>-<entity id>);
// the figures live in its published description, which is written
// by scripts/fec_sweep.py in a fixed form and parsed here. Nothing
// beyond the published document fields is used: no addresses,
// employers, occupations, cities or ZIP codes ever reach the site.
// A figure is a sum of recorded contributions to named committees;
// the page says what was recorded, never what it implies.
// ═══════════════════════════════════════════════════════════════

const FEC_SOURCE = 'FEC bulk data: contributions by individuals';
const FEC_HEAD = /^FEC individual contributions, \d{4}-\d{4} cycle: (\d+) contributions? totalling (-?\$[\d,]+\.\d\d) from .+? to (\d+) committees?, /;
const FEC_RECIPIENTS = /Recipients: (.*)\. FEC filing IDs: /;
// Committee names can hold "; " ("MARKEY COMMITTEE; THE"), so recipients are read
// one "NAME (C########) $amount" at a time rather than split on "; ".
const FEC_NAMED = /(.+?) \((C[0-9A-Z]{8})\) (-?\$[\d,]+\.\d\d)(?:; |$)/y;
const FEC_OTHER = /^other committees \((\d+)\) (-?\$[\d,]+\.\d\d)$/;
let fecPerson = null;

const fecMoney = s => (s.startsWith('-') ? -1 : 1) * parseFloat(s.replace(/[-$,]/g, ''));
const fecFmt = n => (n < 0 ? '-$' : '$') + Math.abs(n).toLocaleString('en-US', { maximumFractionDigits: 0 });
const fecCycle = c => `${c - 1}–${c}`;

// One FEC document → { id, eid, cycle, count, total, committees, recipients, other }, or
// { id, eid, cycle, failed: true } when the description is not in the sweep's form.
function parseFecDocument(id, doc) {
  const m = /^FEC-(\d{4})-(.+)$/.exec(id);
  const rec = { id, eid: m ? m[2] : '', cycle: m ? +m[1] : 0, also: [] };
  const head = FEC_HEAD.exec(doc.description || '');
  const body = FEC_RECIPIENTS.exec(doc.description || '');
  if (!m || !head || !body) return { ...rec, failed: true };
  rec.count = +head[1];
  rec.total = fecMoney(head[2]);
  rec.committees = +head[3];
  rec.recipients = [];
  rec.other = null;
  const text = body[1];
  FEC_NAMED.lastIndex = 0;
  let n, at = 0;
  while (at < text.length && !text.startsWith('other committees (', at) && (n = FEC_NAMED.exec(text))) {
    rec.recipients.push({ name: n[1], cmte: n[2], amount: fecMoney(n[3]) });
    at = FEC_NAMED.lastIndex;
  }
  const rest = text.slice(at), o = FEC_OTHER.exec(rest);
  if (o) rec.other = { n: +o[1], amount: fecMoney(o[2]) };
  else if (rest) return { ...rec, failed: true };
  // Other entities the document cites: a recipient candidate already in the graph
  rec.also = Object.keys(doc.mentions || {}).filter(e => e !== rec.eid);
  return rec;
}

function renderFec() {
  const dashboard = document.getElementById('dashboard');
  const all = Object.entries(docsData || {})
    .filter(([, d]) => d.source === FEC_SOURCE)
    .map(([id, d]) => parseFecDocument(id, d));
  const failed = all.filter(r => r.failed);
  const records = all.filter(r => !r.failed && shown(r.eid));
  const name = id => entitiesData[id]?.name || id;

  // Per person: cycles, totals, and recipient committees summed over the cycles
  const people = d3.groups(records, r => r.eid).map(([eid, rs]) => {
    rs.sort((a, b) => a.cycle - b.cycle);
    const byCmte = new Map();
    rs.forEach(r => r.recipients.forEach(x => {
      const c = byCmte.get(x.cmte) || { name: x.name, cmte: x.cmte, amount: 0, cycles: 0 };
      c.amount += x.amount; c.cycles++;
      byCmte.set(x.cmte, c);
    }));
    return {
      eid, rs,
      total: d3.sum(rs, r => r.total),
      count: d3.sum(rs, r => r.count),
      top: [...byCmte.values()].sort((a, b) => b.amount - a.amount || a.name.localeCompare(b.name)),
    };
  }).sort((a, b) => b.total - a.total || name(a.eid).localeCompare(name(b.eid)));
  if (fecPerson && !people.some(p => p.eid === fecPerson)) fecPerson = null;
  const cycles = records.length ? d3.range(d3.min(records, r => r.cycle), d3.max(records, r => r.cycle) + 1, 2) : [];
  const tile = (label, value, color) => `<div style="background:#12121a;border:1px solid #2a2a3a;padding:10px;border-radius:4px"><div style="color:#888;font-size:10px">${label}</div><div style="color:${color || '#6ea8fe'};font-size:20px;font-weight:600">${value}</div></div>`;

  dashboard.innerHTML = `
    <h2 style="margin-bottom:4px;color:#4ecdc4">FEC Contributions</h2>
    <p style="margin-bottom:4px;color:#888">Contributions by individuals recorded in the Federal Election Commission's bulk data, one record per person and two-year election cycle. Each figure is the sum of the contributions the FEC recorded from that person to the named committees. A contribution is a record that money went to a committee; it is not a statement about why, or about the person. ${undocNote()}</p>
    <p style="margin-bottom:12px;color:#666;font-size:11px">Only dates, amounts, committee names and IDs and FEC filing and record IDs are published; never contributor addresses, employers or occupations. Each record names its top ten recipient committees and sums the rest as “other committees”, so the cross-cycle committee totals below cover the named ones only.</p>
    <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:8px;margin-bottom:12px">
      ${tile('PEOPLE', people.length)}
      ${tile('PERSON-CYCLE RECORDS', records.length)}
      ${tile('CYCLES', cycles.length ? `${fecCycle(cycles[0])} to ${fecCycle(cycles[cycles.length - 1])}` : '—')}
      ${failed.length ? tile('RECORDS NOT READ', failed.length, '#f85149') : ''}
    </div>
    ${failed.length ? `<p style="margin-bottom:12px;color:#f85149;font-size:11px">These record descriptions are not in the expected form and are left out: ${failed.map(r => esc(r.id)).join(', ')}</p>` : ''}
    <p style="margin-bottom:6px;color:#666;font-size:11px">One row per person, one column per election cycle. Circle area grows with the cycle's total; select a circle or “By cycle” for the committees.</p>
    <div id="fec-chart" style="width:100%;overflow-x:auto;margin-bottom:16px"></div>
    <h3 style="color:#4ecdc4;margin-bottom:8px;font-size:13px">By person</h3>
    <table style="margin-bottom:20px"><thead><tr><th>Person</th><th>Cycles</th><th>Contributions</th><th>Total</th><th>Top named recipient committees, all cycles</th><th></th></tr></thead><tbody>
      ${people.map(p => `<tr class="${undocRow(p.eid)}">
        <td>${entityBadge(p.eid)}</td>
        <td>${p.rs.length}</td>
        <td>${p.count}</td>
        <td style="font-weight:600">${fecFmt(p.total)}</td>
        <td style="white-space:normal;color:#888;min-width:240px">${p.top.slice(0, 3).map(c => `${esc(c.name)} <span style="color:#666">(${esc(c.cmte)})</span> ${fecFmt(c.amount)}`).join('; ')}${p.top.length > 3 ? ` <span style="color:#666">+${p.top.length - 3} more</span>` : ''}</td>
        <td><button class="dash-filter ${fecPerson === p.eid ? 'active' : ''}" data-fec-person="${esc(p.eid)}">By cycle</button></td>
      </tr>`).join('') || '<tr><td colspan="6" style="color:#888">No FEC records.</td></tr>'}
    </tbody></table>
    <div id="fec-detail"></div>
  `;

  const drawDetail = () => {
    const el = document.getElementById('fec-detail');
    dashboard.querySelectorAll('button[data-fec-person]').forEach(b => b.classList.toggle('active', b.dataset.fecPerson === fecPerson));
    const p = people.find(q => q.eid === fecPerson);
    if (!p) { el.innerHTML = ''; return; }
    el.innerHTML = `
      <h3 style="color:#4ecdc4;margin-bottom:8px;font-size:13px">${esc(name(p.eid))}, by cycle</h3>
      <table><thead><tr><th>Cycle</th><th>Contributions</th><th>Total</th><th>Recipient committees</th><th>Also cites</th><th>Document</th></tr></thead><tbody>
        ${p.rs.map(r => `<tr>
          <td>${fecCycle(r.cycle)}</td><td>${r.count}</td><td style="font-weight:600">${fecFmt(r.total)}</td>
          <td style="white-space:normal;color:#888;min-width:260px">${r.recipients.map(x => `${esc(x.name)} <span style="color:#666">(${esc(x.cmte)})</span> ${fecFmt(x.amount)}`).join('; ')}${r.other ? `; other committees (${r.other.n}) ${fecFmt(r.other.amount)}` : ''}</td>
          <td style="white-space:normal">${r.also.map(e => entityBadge(e)).join(' ')}</td>
          <td>${esc(r.id)}</td>
        </tr>`).join('')}
      </tbody></table>`;
  };
  const pick = (eid, keep) => { fecPerson = keep || fecPerson !== eid ? eid : null; drawDetail(); if (fecPerson) document.getElementById('fec-detail').scrollIntoView({ block: 'nearest' }); };
  dashboard.querySelectorAll('button[data-fec-person]').forEach(b => b.addEventListener('click', () => pick(b.dataset.fecPerson)));
  drawDetail();
  if (!people.length) return;

  // Chart: person × cycle, circle area by total
  const container = document.getElementById('fec-chart');
  const width = Math.max(720, container.clientWidth || 900);   // narrower screens scroll sideways
  const labelW = 170, rowH = 30, top = 30;
  const height = top + people.length * rowH + 8;
  const x = d3.scalePoint().domain(cycles).range([labelW + 20, width - 30]);
  const maxTotal = d3.max(records, r => r.total) || 1;
  const maxR = Math.min(13, rowH / 2 - 1, x.step() / 2 - 1);
  const radius = t => t > 0 ? Math.max(2.5, Math.sqrt(t / maxTotal) * maxR) : 2.5;
  const color = eid => CLUSTER_COLORS[graphData._nodeMap[eid]?.cluster] || '#4ecdc4';

  const svg = d3.select(container).append('svg').attr('width', width).attr('height', height)
    .attr('role', 'img').attr('aria-label', `FEC contributions: ${people.length} people across ${cycles.length} election cycles. The table below lists the same figures.`);
  svg.append('g').selectAll('text').data(cycles).join('text')
    .attr('x', c => x(c)).attr('y', top - 12).attr('text-anchor', 'middle')
    .attr('fill', '#888').attr('font-size', '9px').attr('font-family', 'inherit').text(c => c);
  svg.append('g').selectAll('line').data(cycles).join('line')
    .attr('x1', c => x(c)).attr('x2', c => x(c)).attr('y1', top - 6).attr('y2', height - 4)
    .attr('stroke', '#1a1a22');
  const rows = svg.append('g').selectAll('g').data(people).join('g')
    .attr('transform', (p, i) => `translate(0,${top + i * rowH + rowH / 2})`);
  rows.append('line').attr('x1', labelW + 10).attr('x2', width - 20).attr('stroke', '#1f1f2a');
  rows.append('text').attr('x', labelW).attr('dy', '0.35em').attr('text-anchor', 'end')
    .attr('fill', '#c8c8d0').attr('font-size', '11px').attr('font-family', 'inherit').style('cursor', 'pointer')
    .text(p => { const n = name(p.eid); return n.length > 24 ? n.slice(0, 23) + '…' : n; })
    .on('click', (e, p) => switchToGraphAndSelect(p.eid))
    .append('title').text(p => `${name(p.eid)}: ${fecFmt(p.total)} over ${p.rs.length} cycle${p.rs.length === 1 ? '' : 's'}`);
  rows.selectAll('circle').data(p => p.rs).join('circle')
    .attr('cx', r => x(r.cycle)).attr('r', r => radius(r.total))
    .attr('fill', r => r.total > 0 ? color(r.eid) : 'none').attr('fill-opacity', 0.75)
    .attr('stroke', r => color(r.eid)).attr('stroke-width', 1)
    .classed('undoc-mark', r => isUndoc(graphData._nodeMap[r.eid]))
    .style('cursor', 'pointer')
    .on('click', (e, r) => pick(r.eid, true))
    .append('title').text(r => `${name(r.eid)}, ${fecCycle(r.cycle)}: ${r.count} contribution${r.count === 1 ? '' : 's'}, ${fecFmt(r.total)}, to ${r.committees} committee${r.committees === 1 ? '' : 's'}` +
      (r.recipients[0] ? `; largest: ${r.recipients[0].name} ${fecFmt(r.recipients[0].amount)}` : ''));
}
