.pragma library
// Battery panel chart data (design doc: battery panel). history = UPower "rate" points [time, W, state]
// in any order; samples = psys readings [time, W] taken on AC. Only discharging points count as the
// PC's own power; charging (1), full (4) and pending charge (5) mark time on AC.
var GAP = 600;   // seconds without a point: suspend or irori not running, break the line

function series(history, samples, now, span, onBattery) {
  const from = now - span;
  const h = history.filter(p => p[0] >= from && p[0] <= now).sort((a, b) => a[0] - b[0]);
  const bands = [];
  for (let i = 0; i < h.length; i++) {
    const s = h[i][2];
    if (s !== 1 && s !== 4 && s !== 5) continue;
    const end = i + 1 < h.length ? h[i + 1][0] : onBattery ? h[i][0] : now;
    const last = bands[bands.length - 1];
    if (last && h[i][0] - last[1] < 1) last[1] = end; else bands.push([h[i][0], end]);
  }
  const out = h.filter(p => p[2] === 2 && p[1] > 0);
  const avg = out.length ? out.reduce((a, p) => a + p[1], 0) / out.length : 0;
  const pts = out.concat(samples.filter(p => p[0] >= from && p[0] <= now)).sort((a, b) => a[0] - b[0]);
  const lines = [];
  for (let i = 0; i < pts.length; i++) {
    // Battery points don't connect to sensor points: the two read differently.
    const p = pts[i], q = pts[i - 1];
    if (!q || p[0] - q[0] > GAP || (p.length > 2) !== (q.length > 2)) lines.push([]);
    lines[lines.length - 1].push([p[0], p[1]]);
  }
  const top = pts.reduce((a, p) => Math.max(a, p[1]), 0);
  return { lines: lines, bands: bands, avg: avg, max: Math.max(20, Math.ceil(top / 10) * 10) };
}
