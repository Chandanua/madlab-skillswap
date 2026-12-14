// Assemble the SkillSwap documentation fragments into one A4 PDF (two passes for TOC page numbers).
// Usage: node build.mjs [partsDir] [outPdf]
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import puppeteer from 'puppeteer-core';
import * as pdfjs from 'pdfjs-dist/legacy/build/pdf.mjs';
import { PDFDocument, PDFName, PDFDict, PDFHexString } from 'pdf-lib';

const DOC = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const PARTS_DIR = process.argv[2] ? path.resolve(process.argv[2]) : path.join(DOC, 'parts');
const OUT_PDF = process.argv[3] ? path.resolve(process.argv[3]) : path.join(DOC, '..', 'SkillSwap_Technical_Document_and_User_Manual.pdf');
const BROWSERS = [process.env.BROWSER,
  'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe',
  'C:\\Program Files\\Microsoft\\Edge\\Application\\msedge.exe',
  'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe',
  '/usr/bin/google-chrome', '/usr/bin/chromium', '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'].filter(Boolean);
const EDGE = BROWSERS.find((p) => fs.existsSync(p));
if (!EDGE) throw new Error('Microsoft Edge or Google Chrome was not found. Set the BROWSER environment variable to the browser executable.');
const BUILD_HTML = path.join(DOC, '_build.html');
const DATE = '14 December 2026';
const DEVICE_HTML = fs.readFileSync(path.join(path.dirname(fileURLToPath(import.meta.url)), 'device.html'), 'utf8');

const PARTS = [
  { letter: 'A', title: 'Technical Document',
    desc: 'How SkillSwap is designed, built, tested and shipped: requirements, architecture, data, state management, user interface, quality assurance and deployment.',
    files: ['a1_intro_stack_arch.html', 'a2_data_models_state.html', 'a3_ui_qa_build.html'] },
  { letter: 'B', title: 'User Manual',
    desc: 'A step-by-step guide for students: install the app, find people nearby, post a skill, swap and chat.',
    files: ['b_user_manual.html'] },
];

const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
const stripTags = (s) => s.replace(/<[^>]+>/g, '').replace(/\s+/g, ' ').trim();
const decode = (s) => s.replace(/&amp;/g, '&').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&#39;/g, "'").replace(/&nbsp;/g, ' ');
const norm = (s) => decode(s).toLowerCase().replace(/[^a-z0-9]+/g, '');

// Offer line-break points inside identifiers that sit in table cells (after / . _ and before generics),
// so narrow columns wrap at natural boundaries instead of in the middle of a word.
function softBreaks(html) {
  return html.replace(/<table\b[\s\S]*?<\/table>/g, (tbl) =>
    tbl.replace(/<code>([^<]*)<\/code>/g, (m, inner) => '<code>' + inner
      .replace(/\//g, '/<wbr>')
      .replace(/([A-Za-z0-9])_(?=[A-Za-z])/g, '$1_<wbr>')
      .replace(/([A-Za-z])\.(?=[A-Za-z])/g, '$1.<wbr>')
      .replace(/&lt;(?=[A-Za-z])/g, '&lt;<wbr>')
      .replace(/,(?=[A-Za-z])/g, ',<wbr>') + '</code>'));
}

function readPart(part) {
  return softBreaks(part.files.map((f) => {
    const p = path.join(PARTS_DIR, f);
    if (!fs.existsSync(p)) { console.warn('  (missing fragment ' + f + ')'); return ''; }
    return fs.readFileSync(p, 'utf8').replace(/<!--\s*END\s*-->/g, '').replace(/<!--\s*DEVICE-VERIFICATION\s*-->/g, () => DEVICE_HTML);
  }).join('\n'));
}

// Number chapters and sections, collect the TOC.
function numberPart(html, letter) {
  let ch = 0, sec = 0, secId = null;
  const toc = [];
  const out = html.replace(/<section class="chapter"([^>]*)>|<h1([^>]*)>([\s\S]*?)<\/h1>|<h2([^>]*)>([\s\S]*?)<\/h2>/g,
    (m, secAttrs, h1a, h1t, h2a, h2t) => {
      if (secAttrs !== undefined) {
        const id = /id="([^"]+)"/.exec(secAttrs);
        secId = id ? id[1] : null;
        return m;
      }
      if (h1t !== undefined) {
        ch++; sec = 0;
        const id = secId || ('ch-' + letter + '-' + ch);
        toc.push({ level: 1, num: String(ch), text: stripTags(h1t), id });
        return '<h1' + h1a + ' data-toc="' + id + '"><span class="hn">' + ch + '</span> ' + h1t + '</h1>';
      }
      sec++;
      const idm = /id="([^"]+)"/.exec(h2a);
      const id = idm ? idm[1] : 'sec-' + letter + '-' + ch + '-' + sec;
      toc.push({ level: 2, num: ch + '.' + sec, text: stripTags(h2t), id });
      const attrs = idm ? h2a : h2a + ' id="' + id + '"';
      return '<h2' + attrs + ' data-toc="' + id + '"><span class="hn">' + ch + '.' + sec + '</span> ' + h2t + '</h2>';
    });
  return { html: out, toc };
}

function buildHtml(css, pages) {
  const parts = PARTS.map((p) => {
    const raw = readPart(p);
    const n = numberPart(raw, p.letter);
    return { ...p, html: n.html, toc: n.toc };
  });

  const tocRows = parts.map((p) => {
    const rows = p.toc.map((e) => {
      const pg = pages && pages[e.id] ? pages[e.id] : '';
      return '<a href="#' + e.id + '" class="toc-row ' + (e.level === 1 ? 'ch' : 'sec') + '"><span class="n">' + e.num + '</span><span class="t">' + e.text + '</span><span class="dots"></span><span class="pg">' + (pg || '00') + '</span></a>';
    }).join('\n');
    return '<div class="toc-part">Part ' + p.letter + ' \u2014 ' + p.title + '</div>\n' + rows;
  }).join('\n');

  const partPage = (p) => '<section class="part-page" id="part-' + p.letter + '"><div class="kicker">Part</div><div class="letter">' + p.letter + '</div><h1 class="part-title">' + p.title + '</h1><p>' + p.desc + '</p><ol>' +
    p.toc.filter((e) => e.level === 1).map((e) => '<li>' + e.text + '</li>').join('') + '</ol></section>';

  const cover = '<section class="cover"><div class="brand"><img src="screenshots/16_app_icon.png" alt=""><span>SkillSwap</span></div>' +
    '<h1 class="cover-title">Technical Document <br>&amp; User Manual</h1>' +
    '<div class="cover-sub">A hyper-local, offline skill-barter app for students. Teach what you know, learn what you need, with people nearby.</div>' +
    '<div class="meta"><div><b>Project</b><span>SkillSwap</span></div><div><b>Platform</b><span>Android 7.0 and newer</span></div><div><b>Built with</b><span>Flutter 3.50.3, Material 3</span></div><div><b>Version</b><span>1.0.0 (build 1)</span></div><div><b>Package</b><span>com.skillswap.skillswap</span></div><div><b>Date</b><span>' + DATE + '</span></div></div>' +
    '<div class="phones"><img class="p1" src="screenshots/01_home.png" alt=""><img class="p2" src="screenshots/15_home_dark.png" alt=""></div>' +
    '<div class="foot">Frontend only \u00B7 100% offline \u00B7 No accounts \u00B7 No internet permission</div></section>';

  const body = cover +
    '<section class="toc"><div class="toc-title">Contents</div>' + tocRows + '</section>' +
    parts.map((p) => partPage(p) + '<div class="part-body">' + p.html + '</div>').join('\n');

  const html = '<!DOCTYPE html><html lang="en-GB"><head><meta charset="utf-8"><title>SkillSwap \u2014 Technical Document and User Manual</title><style>' + css + '</style></head><body>' + body + '</body></html>';

  const headings = [];
  const hre = /<h([123])([^>]*)>([\s\S]*?)<\/h\1>/g;
  let m;
  while ((m = hre.exec(html))) {
    const idm = /data-toc="([^"]+)"/.exec(m[2]);
    headings.push({ level: +m[1], text: stripTags(m[3]), id: idm ? idm[1] : null });
  }
  return { html, parts, headings };
}

async function printPdf(browser, outPath) {
  const page = await browser.newPage();
  await page.goto(pathToFileURL(BUILD_HTML).href, { waitUntil: 'networkidle0', timeout: 120000 });
  await page.evaluate(() => document.fonts.ready);
  fs.mkdirSync(path.dirname(outPath), { recursive: true });
  await page.pdf({ path: outPath, preferCSSPageSize: true, printBackground: true, outline: true, tagged: true, displayHeaderFooter: false, timeout: 240000 });
  await page.close();
}

async function outlinePages(pdfPath) {
  const data = new Uint8Array(fs.readFileSync(pdfPath));
  const doc = await pdfjs.getDocument({ data, useSystemFonts: false, disableFontFace: true }).promise;
  const flat = [];
  async function walk(items) {
    for (const it of items || []) {
      let dest = it.dest;
      if (typeof dest === 'string') dest = await doc.getDestination(dest);
      let page = null;
      if (Array.isArray(dest) && dest[0] && typeof dest[0] === 'object') page = (await doc.getPageIndex(dest[0])) + 1;
      flat.push({ title: it.title, page });
      if (it.items && it.items.length) await walk(it.items);
    }
  }
  await walk(await doc.getOutline());
  return { numPages: doc.numPages, flat };
}

function mapPages(headings, flat) {
  const pages = {};
  let j = 0;
  for (const h of headings) {
    const target = norm(h.text);
    for (let k = j; k < flat.length; k++) {
      if (flat[k].page && norm(flat[k].title).includes(target)) {
        if (h.id) pages[h.id] = flat[k].page;
        j = k + 1;
        break;
      }
    }
  }
  return pages;
}

// The print engine repeats the text of a heading that starts a page and glues a chapter number to its title in
// the bookmarks panel. Clean the bookmark titles and set the document properties after printing.
function cleanTitle(t) {
  let s = t.replace(/\s+/g, ' ').trim();
  s = s.replace(/^(\d+(?:\.\d+)*)\1\s+(.+?)\s+\2$/, '$1 $2');
  s = s.replace(/^(\d+(?:\.\d+)*)(?=[^\d.\s])/, '$1 ');
  if (s === 'TechnicalDocument& User Manual') s = 'Technical Document & User Manual';
  return s;
}

async function tidyPdf(file) {
  const pdf = await PDFDocument.load(fs.readFileSync(file), { updateMetadata: false });
  let total = 0, changed = 0;
  const walk = (parent) => {
    let node = parent.lookup(PDFName.of('First'));
    while (node instanceof PDFDict) {
      total++;
      const title = node.lookup(PDFName.of('Title'));
      if (title && typeof title.decodeText === 'function') {
        const before = title.decodeText(), after = cleanTitle(before);
        if (after !== before) { node.set(PDFName.of('Title'), PDFHexString.fromText(after)); changed++; }
      }
      if (node.has(PDFName.of('First'))) walk(node);
      node = node.has(PDFName.of('Next')) ? node.lookup(PDFName.of('Next')) : undefined;
    }
  };
  const outlines = pdf.catalog.lookup(PDFName.of('Outlines'));
  if (outlines instanceof PDFDict) walk(outlines);
  pdf.setTitle('SkillSwap — Technical Document and User Manual');
  pdf.setSubject('Technical document and user manual for the SkillSwap Android app');
  pdf.setCreator('SkillSwap documentation build');
  pdf.setProducer('Chromium print engine, pdf-lib');
  fs.writeFileSync(file, await pdf.save({ useObjectStreams: false }));
  return { total, changed };
}

const css = fs.readFileSync(path.join(DOC, 'style.css'), 'utf8');
const browser = await puppeteer.launch({ executablePath: EDGE, headless: true, args: ['--no-sandbox', '--allow-file-access-from-files', '--font-render-hinting=none'] });
try {
  // pass 1: placeholder page numbers
  let b = buildHtml(css, null);
  fs.writeFileSync(BUILD_HTML, b.html);
  const pass1 = OUT_PDF.replace(/\.pdf$/, '.pass1.pdf');
  await printPdf(browser, pass1);
  const o1 = await outlinePages(pass1);
  const pages = mapPages(b.headings, o1.flat);
  console.log('pass 1: ' + o1.numPages + ' pages, ' + o1.flat.length + ' outline entries, mapped ' + Object.keys(pages).length + ' headings');

  // pass 2: real page numbers
  b = buildHtml(css, pages);
  fs.writeFileSync(BUILD_HTML, b.html);
  await printPdf(browser, OUT_PDF);
  const o2 = await outlinePages(OUT_PDF);
  const pages2 = mapPages(b.headings, o2.flat);
  const changed = Object.keys(pages).filter((k) => pages[k] !== pages2[k]);
  console.log('pass 2: ' + o2.numPages + ' pages; TOC numbers that moved between passes: ' + changed.length);
  fs.rmSync(pass1, { force: true });
  const fixed = await tidyPdf(OUT_PDF);
  console.log('bookmarks: ' + fixed.total + ' entries, ' + fixed.changed + ' titles tidied');
  console.log('wrote ' + OUT_PDF + ' (' + Math.round(fs.statSync(OUT_PDF).size / 1024) + ' KB)');
} finally {
  await browser.close();
}
