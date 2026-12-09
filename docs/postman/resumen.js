// Resume un reporte JSON de newman: promedio, mínimo, máximo y p95 por endpoint.
const fs = require("fs");
const run = JSON.parse(fs.readFileSync(process.argv[2], "utf8")).run;
const by = {};
const seen = new Set(); // el reporte JSON repite la primera ejecución (login en pre-request)
for (const ex of run.executions) {
  if (!ex.response || seen.has(ex.id + ":" + ex.cursor.iteration)) continue;
  seen.add(ex.id + ":" + ex.cursor.iteration);
  (by[ex.item.name] ||= []).push(ex.response.responseTime);
}
const out = Object.entries(by).map(([name, t]) => {
  const s = [...t].sort((a, b) => a - b);
  const avg = s.reduce((a, b) => a + b, 0) / s.length;
  return { name, n: s.length, avg: +avg.toFixed(1), min: s[0], max: s.at(-1), p95: s[Math.ceil(s.length * 0.95) - 1] };
});
console.log(JSON.stringify(out, null, 1));
