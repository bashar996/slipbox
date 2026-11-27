// Builds test fixtures from the reference JavaScript at a fixed clock.
const fs = require('fs'), path = require('path'); const [core, out] = process.argv.slice(2);
const NOW = 1795000000000; Date.now = () => NOW; global.window = {};
eval(fs.readFileSync(core, 'utf8')); const SB = window.SB, d = SB.SEED();
// The web app's exportJson(): JSON.stringify({ app, version, exportedAt, d }, null, 2)
fs.writeFileSync(path.join(out, 'web-backup.json'), JSON.stringify({ app: 'slipbox', version: 2, exportedAt: new Date(NOW).toISOString(), d }, null, 2));
fs.writeFileSync(path.join(out, 'box.md'), SB.boxMarkdown(d));
d.projects.forEach(p => fs.writeFileSync(path.join(out, `project-${p.id}.md`), SB.projectMarkdown(p, d)));
fs.writeFileSync(path.join(out, 'clock.txt'), String(NOW));
console.log('fixtures at NOW =', NOW, new Date(NOW).toISOString());
