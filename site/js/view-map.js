// Geo Map view.
// Classic script: shares one global scope with the other files in site/js,
// loaded in the order listed in index.html.

// ═══════════════════════════════════════════════════════════════
// GEOGRAPHIC MAP
// ═══════════════════════════════════════════════════════════════

function renderMap() {
  const dash = document.getElementById('dashboard');
  dash.innerHTML = '<h2 style="margin-bottom:4px">Geographic Map</h2><p style="margin-bottom:12px">Entities with a recorded location (mostly properties), with their connections. ' + undocNote() + '</p><div id="map-container" style="width:100%;height:min(60vh, 560px)"></div>';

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
  // Places can sit a few pixels apart, so markers carry a number and the
  // names are in the list under the map.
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

  // Mercator projection centered on Americas
  const projection = d3.geoMercator()
    .center([-72, 30])
    .scale(Math.min(width, height) * 1.8)
    .translate([width / 2, height / 2]);

  const path = d3.geoPath().projection(projection);

  // Load world basemap
  const worldUrl = 'vendor/land-110m.json';
  fetch(worldUrl).then(r => r.json()).then(world => {
    const land = topojson.feature(world, world.objects.land);

    // Draw land
    svg.append('g').selectAll('path')
      .data(land.features).join('path')
      .attr('d', path)
      .attr('fill', '#151520')
      .attr('stroke', '#252535')
      .attr('stroke-width', 0.5);

    // Draw graticule
    svg.append('path')
      .datum(d3.geoGraticule10())
      .attr('d', path)
      .attr('fill', 'none')
      .attr('stroke', '#1a1a25')
      .attr('stroke-width', 0.3);

    // Connection lines from epstein to each property
    const epsteinLoc = locations.find(l => l.id === 'east_71st') || locations[0];
    locations.forEach(loc => {
      if (loc.id === epsteinLoc.id) return;
      svg.append('path')
        .datum({type: 'LineString', coordinates: [[epsteinLoc.lon, epsteinLoc.lat], [loc.lon, loc.lat]]})
        .attr('d', path)
        .attr('fill', 'none')
        .attr('stroke', '#3a3a5a')
        .attr('stroke-width', 1)
        .attr('stroke-dasharray', '4,4')
        .attr('opacity', 0.5);
    });

    // Location markers
    const markers = svg.append('g').selectAll('g')
      .data(locations).join('g')
      .attr('transform', d => {
        const [x, y] = projection([d.lon, d.lat]);
        return `translate(${x},${y})`;
      })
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
      .attr('r', d => 4 + Math.sqrt(d.mention_count || 1) * 0.5)
      .attr('fill', d => CLUSTER_COLORS[d.cluster] || '#636e72')
      .attr('stroke', d => d.has_evidence ? '#4caf50' : '#f0ad4e')
      .attr('stroke-width', 1.5)
      .attr('opacity', 0.9)
      .classed('undoc-mark', isUndoc);

    // Number label, matching the list under the map
    markers.append('text')
      .text(d => d.num)
      .attr('x', 11).attr('y', -7)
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
    svg.call(d3.zoom().scaleExtent([0.5, 8]).on('zoom', e => {
      svg.selectAll('g').attr('transform', e.transform);
      svg.selectAll('path').attr('transform', e.transform);
    }));

  }).catch(err => {
    // Fallback: plot points without basemap
    console.warn('Could not load world basemap:', err);
    const markers = svg.append('g').selectAll('circle')
      .data(locations).join('circle')
      .attr('cx', d => projection([d.lon, d.lat])[0])
      .attr('cy', d => projection([d.lon, d.lat])[1])
      .attr('r', 6)
      .attr('fill', d => CLUSTER_COLORS[d.cluster] || '#636e72')
      .attr('stroke', '#4caf50')
      .attr('stroke-width', 1.5)
      .classed('undoc-mark', isUndoc);
  });
}
