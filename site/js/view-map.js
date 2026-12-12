// Geo Map view.
// Classic script: shares one global scope with the other files in site/js,
// loaded in the order listed in index.html.

// ═══════════════════════════════════════════════════════════════
// GEOGRAPHIC MAP
// ═══════════════════════════════════════════════════════════════

function renderMap() {
  const dash = document.getElementById('dashboard');
  dash.innerHTML = '<h2 style="margin-bottom:4px">Geographic Map</h2><p style="margin-bottom:12px">Entities with a recorded location (mostly properties), with their connections. Places too close to tell apart are drawn side by side, each joined by a short line to its location. ' + undocNote() + '</p><div id="map-container" style="width:100%;height:min(60vh, 560px)"></div>';

  const container = document.getElementById('map-container');
  const width = container.clientWidth || 900;
  const height = container.clientHeight || 600;

  // Collect entities with location data
  const locations = graphData.nodes.filter(n => {
    if (!shown(n.id)) return false;
    const ent = entitiesData?.[n.id];
    return ent?.location?.lat && ent?.location?.lon;
  }).map(n => {
    const ent = entitiesData[n.id];
    return { ...n, lat: ent.location.lat, lon: ent.location.lon, address: ent.location.address || '' };
  }).sort((a, b) => b.lat - a.lat || a.lon - b.lon);
  // Markers carry a number; the names are in the list under the map.
  locations.forEach((l, i) => l.num = i + 1);

  if (!locations.length) {
    container.innerHTML = '<p style="color:#888;padding:40px">No entities with location data found.</p>';
    return;
  }

  // Find connected people for each location
  const locationConnections = {};
  locations.forEach(loc => {
    const conns = new Set();
    graphData.links.forEach(l => {
      const s = l.source.id || l.source, t = l.target.id || l.target;
      if (s === loc.id) conns.add(t);
      if (t === loc.id) conns.add(s);
    });
    locationConnections[loc.id] = [...conns].filter(c => {
      if (!shown(c)) return false;
      const e = entitiesData[c];
      return e && !e.location; // people, not other locations
    });
  });

  // The list: one row per place, keyboard reachable, same numbers as the map
  const list = document.createElement('table');
  list.style.marginTop = '12px';
  list.innerHTML = `<thead><tr><th>#</th><th>Place</th><th>Address</th><th>Connected entities</th></tr></thead><tbody>
    ${locations.map(l => `<tr class="clickable ${undocRow(l.id)}" onclick="switchToGraphAndSelect('${esc(l.id)}')">
      <td style="color:#f0ad4e;font-weight:600">${l.num}</td>
      <td><strong>${esc(l.name)}</strong></td>
      <td style="white-space:normal;color:#888">${esc(l.address)}</td>
      <td style="white-space:normal">${locationConnections[l.id].length}: ${locationConnections[l.id].slice(0, 8).map(c => entityBadge(c)).join(' ')}${locationConnections[l.id].length > 8 ? ' …' : ''}</td>
    </tr>`).join('')}</tbody>`;
  container.after(list);

  const svg = d3.select('#map-container').append('svg')
    .attr('width', width).attr('height', height)
    .style('background', '#080812');

  // Mercator projection fitted to the places, with room for the markers
  const projection = d3.geoMercator()
    .center([-72, 30])
    .scale(Math.min(width, height) * 1.8)
    .translate([width / 2, height / 2]);
  if (locations.length > 1) projection.fitExtent([[60, 50], [width - 60, height - 50]],
    { type: 'MultiPoint', coordinates: locations.map(l => [l.lon, l.lat]) });
  placeMarkers(locations, projection);

  const path = d3.geoPath().projection(projection);
  const root = svg.append('g');   // everything the zoom moves

  // Load world basemap
  const worldUrl = 'vendor/land-110m.json';
  fetch(worldUrl).then(r => r.json()).then(world => {
    const land = topojson.feature(world, world.objects.land);

    // Draw land
    root.append('g').selectAll('path')
      .data(land.features).join('path')
      .attr('d', path)
      .attr('fill', '#151520')
      .attr('stroke', '#252535')
      .attr('stroke-width', 0.5);

    // Draw graticule
    root.append('path')
      .datum(d3.geoGraticule10())
      .attr('d', path)
      .attr('fill', 'none')
      .attr('stroke', '#1a1a25')
      .attr('stroke-width', 0.3);

    // Connection lines from epstein to each property
    const epsteinLoc = locations.find(l => l.id === 'east_71st') || locations[0];
    locations.forEach(loc => {
      if (loc.id === epsteinLoc.id) return;
      root.append('path')
        .datum({type: 'LineString', coordinates: [[epsteinLoc.lon, epsteinLoc.lat], [loc.lon, loc.lat]]})
        .attr('d', path)
        .attr('fill', 'none')
        .attr('stroke', '#3a3a5a')
        .attr('stroke-width', 1)
        .attr('stroke-dasharray', '4,4')
        .attr('opacity', 0.5);
    });

    // Leader lines from a moved marker back to its place, and a dot at the place
    const moved = locations.filter(d => d.mx !== d.px || d.my !== d.py);
    root.append('g').selectAll('line').data(moved).join('line')
      .attr('x1', d => d.px).attr('y1', d => d.py).attr('x2', d => d.mx).attr('y2', d => d.my)
      .attr('stroke', '#888').attr('stroke-width', 0.8).attr('opacity', 0.7);
    root.append('g').selectAll('circle').data(moved).join('circle')
      .attr('cx', d => d.px).attr('cy', d => d.py).attr('r', 2).attr('fill', '#c8c8d0');

    // Location markers
    const markers = root.append('g').selectAll('g')
      .data(locations).join('g')
      .attr('class', 'map-marker')
      .attr('transform', d => `translate(${d.mx},${d.my})`)
      .style('cursor', 'pointer');

    // Pulsing outer ring for evidence
    markers.append('circle')
      .attr('r', d => d.has_evidence ? 14 : 10)
      .attr('fill', 'none')
      .attr('stroke', d => d.has_evidence ? '#4caf50' : '#f0ad4e')
      .attr('stroke-width', 1)
      .attr('opacity', 0.3);

    // Main dot
    markers.append('circle')
      .attr('r', d => d.dotR)
      .attr('fill', d => CLUSTER_COLORS[d.cluster] || '#636e72')
      .attr('stroke', d => d.has_evidence ? '#4caf50' : '#f0ad4e')
      .attr('stroke-width', 1.5)
      .attr('opacity', 0.9)
      .classed('undoc-mark', isUndoc);

    // Number label, matching the list under the map
    markers.append('text')
      .text(d => d.num)
      .attr('x', d => d.lx).attr('y', d => d.ly)
      .attr('text-anchor', 'middle').attr('dy', '0.35em')
      .attr('fill', '#f0ad4e')
      .attr('font-size', '12px')
      .attr('font-weight', 600)
      .attr('font-family', 'inherit')
      .attr('paint-order', 'stroke').attr('stroke', '#080812').attr('stroke-width', 3);

    // Tooltip on hover
    d3.selectAll('.map-tooltip').remove();
    const tooltip = d3.select('body').append('div')
      .attr('class', 'map-tooltip')
      .style('position', 'absolute')
      .style('background', '#1a1a2a')
      .style('border', '1px solid #333')
      .style('padding', '8px 12px')
      .style('border-radius', '4px')
      .style('font-size', '11px')
      .style('color', '#c8c8d0')
      .style('pointer-events', 'none')
      .style('display', 'none')
      .style('z-index', '1000');

    markers.on('mouseover', (e, d) => {
      const people = locationConnections[d.id] || [];
      const names = people.slice(0, 8).map(pid => entitiesData[pid]?.name || pid).join(', ');
      tooltip.html(`<strong>${d.num}. ${esc(d.name)}</strong><br>${esc(d.address)}<br><br>` +
        `<span style="color:#6ea8fe">${people.length} connected entities</span>` +
        (names ? `<br><span style="color:#888">${esc(names)}${people.length > 8 ? '...' : ''}</span>` : ''))
        .style('display', 'block')
        .style('left', (e.pageX + 12) + 'px')
        .style('top', (e.pageY - 10) + 'px');
    }).on('mousemove', e => {
      tooltip.style('left', (e.pageX + 12) + 'px').style('top', (e.pageY - 10) + 'px');
    }).on('mouseout', () => tooltip.style('display', 'none'))
    .on('click', (e, d) => { tooltip.style('display', 'none'); switchToGraphAndSelect(d.id); e.stopPropagation(); });

    // Zoom
    svg.call(d3.zoom().scaleExtent([0.5, 8]).on('zoom', e => root.attr('transform', e.transform)));

  }).catch(err => {
    // Fallback: plot points without basemap
    console.warn('Could not load world basemap:', err);
    const markers = root.append('g').selectAll('circle')
      .data(locations).join('circle')
      .attr('cx', d => d.mx)
      .attr('cy', d => d.my)
      .attr('r', 6)
      .attr('fill', d => CLUSTER_COLORS[d.cluster] || '#636e72')
      .attr('stroke', '#4caf50')
      .attr('stroke-width', 1.5)
      .classed('undoc-mark', isUndoc);
  });
}

// Places that would overlap on the map are drawn as a group: the markers sit
// on a small ring around the group's centre, each joined by a line to its
// place. Deterministic: places are taken in list order, and groups whose
// rings still touch are merged until none do. Sets on each place the
// projected point (px, py), the marker centre (mx, my), the dot radius
// (dotR) and the number label offset (lx, ly).
function placeMarkers(locations, projection) {
  const gap = 4;
  locations.forEach(l => {
    [l.px, l.py] = projection([l.lon, l.lat]);
    l.dotR = 4 + Math.sqrt(l.mention_count || 1) * 0.5;
    l.size = Math.max(l.dotR, l.has_evidence ? 14 : 10);   // the larger of dot and outer ring
  });
  let groups = locations.map(l => [l]);
  const layout = g => {
    const cx = d3.mean(g, l => l.px), cy = d3.mean(g, l => l.py);
    const big = d3.max(g, l => l.size);
    const r = g.length < 2 ? 0 : (big + gap / 2) / Math.sin(Math.PI / g.length);
    g.forEach((l, j) => {
      const a = -Math.PI / 2 + 2 * Math.PI * j / g.length;
      l.mx = g.length < 2 ? l.px : cx + r * Math.cos(a);
      l.my = g.length < 2 ? l.py : cy + r * Math.sin(a);
      const lr = l.size + 8;   // number just outside the marker, away from the centre
      [l.lx, l.ly] = g.length < 2 ? [11, -12] : [lr * Math.cos(a), lr * Math.sin(a)];
    });
  };
  const touch = (a, b) => a.some(l => b.some(m => Math.hypot(l.mx - m.mx, l.my - m.my) < l.size + m.size + gap));
  for (let merged = true; merged;) {
    merged = false;
    groups.forEach(layout);
    outer: for (let i = 0; i < groups.length; i++) {
      for (let j = i + 1; j < groups.length; j++) {
        if (touch(groups[i], groups[j])) {
          groups[i] = groups[i].concat(groups[j]).sort((a, b) => a.num - b.num);
          groups.splice(j, 1);
          merged = true;
          break outer;
        }
      }
    }
  }
}
