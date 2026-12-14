// Static checks on the assembled HTML (run after build.mjs): node check.mjs [partsDir]
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const DOC = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const partsDir = process.argv[2] ? path.resolve(process.argv[2]) : path.join(DOC, 'parts');
const html = fs.readFileSync(path.join(DOC, '_build.html'), 'utf8');
const body = html.replace(/<style>[\s\S]*?<\/style>/, '');

const problems = [];
const warn = (m) => problems.push(m);

// 1. ids unique
const ids = [...body.matchAll(/\bid="([^"]+)"/g)].map((m) => m[1]);
const seen = new Map();
for (const id of ids) seen.set(id, (seen.get(id) || 0) + 1);
for (const [id, n] of seen) if (n > 1) warn('duplicate id "' + id + '" x' + n);

// 2. internal links resolve
const idSet = new Set(ids);
const links = [...body.matchAll(/href="#([^"]*)"/g)].map((m) => m[1]);
for (const l of links) if (!idSet.has(l)) warn('broken internal link #' + l);

// 3. images exist
const srcs = [...body.matchAll(/src="([^"]+)"/g)].map((m) => m[1]);
for (const s of srcs) {
  if (/^https?:|^data:/.test(s)) { warn('external/embedded image: ' + s.slice(0, 60)); continue; }
  if (!fs.existsSync(path.join(DOC, s))) warn('missing image file ' + s);
}
const used = new Set(srcs);

// 4. forbidden or leftover content
if (/<!--\s*END\s*-->/.test(body)) warn('leftover <!-- END --> marker');
if (/<!--\s*DEVICE-VERIFICATION\s*-->/.test(body)) warn('device-verification placeholder not replaced');
if (/<script\b/i.test(body)) warn('<script> found in fragments');
if (/<style\b/i.test(body)) warn('<style> found in fragments');
if (/\b(TODO|TBD|FIXME|lorem ipsum)\b/i.test(body)) warn('placeholder text (TODO/TBD/FIXME/lorem) found');
if (/https?:\/\/(?!www\.w3\.org)/.test(body.replace(/<!--[\s\S]*?-->/g, ''))) warn('http(s) URL present in body (offline doc should not need one): ' + (body.match(/https?:\/\/[^\s"'<)]+/) || [''])[0]);
if (/3 pending requests|three pending requests/i.test(body)) warn('stale "3 pending requests" claim (the Swaps badge shows 4)');
if (/[—]{2}|--\s/.test(body.replace(/<!--[\s\S]*?-->/g, '').replace(/<pre[\s\S]*?<\/pre>/g, '').replace(/<code>[\s\S]*?<\/code>/g, ''))) warn('suspicious dash pattern');
if (/[A-Za-z]:[\\/]Users[\\/]|[\w.+-]+@[\w-]+\.[\w.]+/.test(html)) warn('possible personal path or e-mail address in the document');

// 5. structure
const chapters = [...body.matchAll(/<section class="chapter"[^>]*id="([^"]+)"/g)].map((m) => m[1]);
const h1s = (body.match(/<h1(?![^>]*part-title|[^>]*cover-title)[^>]*>/g) || []).length;
if (chapters.length !== h1s) warn('chapter sections (' + chapters.length + ') != h1 headings (' + h1s + ')');
const tagBal = (tag) => {
  const open = (body.match(new RegExp('<' + tag + '[\\s>]', 'g')) || []).length;
  const close = (body.match(new RegExp('</' + tag + '>', 'g')) || []).length;
  if (open !== close) warn('unbalanced <' + tag + '>: ' + open + ' open vs ' + close + ' close');
};
['section', 'table', 'tbody', 'thead', 'figure', 'figcaption', 'svg', 'ul', 'ol', 'pre', 'div', 'p', 'h1', 'h2', 'h3', 'caption'].forEach(tagBal);

// 6. screenshot usage
const shotsDir = path.join(DOC, 'screenshots');
const unused = fs.readdirSync(shotsDir).filter((f) => f.endsWith('.png') && !used.has('screenshots/' + f));

// 7. word counts per fragment
const stats = [];
if (fs.existsSync(partsDir)) {
  for (const f of fs.readdirSync(partsDir).sort()) {
    const t = fs.readFileSync(path.join(partsDir, f), 'utf8');
    const words = t.replace(/<svg[\s\S]*?<\/svg>/g, ' ').replace(/<[^>]+>/g, ' ').split(/\s+/).filter(Boolean).length;
    stats.push(f + ': ' + Math.round(t.length / 1024) + ' KB, ~' + words + ' words, ' + (t.match(/<section class="chapter"/g) || []).length + ' chapters, ' + (t.match(/<h2/g) || []).length + ' sections, ' + (t.match(/<svg/g) || []).length + ' diagrams, ' + (t.match(/<table/g) || []).length + ' tables, ' + (t.match(/<img/g) || []).length + ' images');
  }
}

console.log(stats.join('\n'));
console.log('ids: ' + ids.length + ', internal links: ' + links.length + ', images: ' + srcs.length + ' (unique ' + used.size + ')');
console.log('screenshots not used in the document: ' + (unused.join(', ') || 'none'));
console.log(problems.length ? 'PROBLEMS (' + problems.length + '):\n - ' + problems.join('\n - ') : 'no problems found');
process.exit(problems.length ? 1 : 0);
