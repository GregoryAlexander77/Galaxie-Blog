// Makes the kendo.<name>.critical.min.css files in /styles (2026-12-07): the rules of each Kendo stylesheet that the blog's
// public pages use. includes/templates/head.cfm loads the small copy first, so the page doesn't wait for the whole stylesheet,
// and loads the whole stylesheet right after it without making the page wait. Every rule of the small copy is also in the whole
// stylesheet, so once that is there the styles are exactly as before.
//
// How: it opens public pages of a running blog in Chromium (a phone and a computer), and keeps every rule with a selector that
// matches something on one of them (with :hover, :focus, ::before and the like taken off, so their rules are kept too). @font-face,
// @keyframes and @import are always kept. The file text is copied as it is, nothing is rewritten.
// Run it again after a Kendo update, or when the public pages get a Kendo widget they didn't have, with Node.js, postcss 8 and
// puppeteer-core, eg. in Docker:
//   node build-critical-css.js <styles folder> <output folder> <comma list of .min.css files> <comma list of page addresses>
// Afterwards, check that a page drawn with only the small copies looks the same as with the whole stylesheets.
const fs = require('fs'), path = require('path'), zlib = require('zlib');
const postcss = require('postcss');
const puppeteer = require('puppeteer-core');
const [,, srcDir, outDir, filesArg, pagesArg] = process.argv;
const files = filesArg.split(','); const pages = pagesArg.split(',');
const KEEP_AT = /^(-webkit-|-moz-)?(font-face|charset|import|keyframes|page|namespace)$/i;
function strip(sel) {
  let s = sel.replace(/::?-?[a-zA-Z-]+\((?:[^()]|\([^()]*\))*\)/g, '').replace(/::?-?[a-zA-Z][a-zA-Z0-9-]*/g, '');
  s = s.trim().replace(/[>+~]\s*$/, '').trim();
  return s || '*';
}
const parsed = {}; const all = new Set();
for (const f of files) {
  const root = postcss.parse(fs.readFileSync(path.join(srcDir, f), 'utf8'));
  parsed[f] = root;
  root.walkRules(r => { if (r.parent.type === 'atrule' && /keyframes/i.test(r.parent.name)) return; r.selectors.forEach(s => all.add(strip(s))); });
}
const list = [...all]; console.log('distinct stripped selectors', list.length);
(async () => {
  const b = await puppeteer.launch({ executablePath: process.env.CHROME_PATH || '/usr/bin/chromium', headless: 'new', args: ['--no-sandbox', '--disable-dev-shm-usage'] });
  const matched = new Set();
  const views = [ { name: 'phone', w: 412, h: 823, m: true, ua: 'Mozilla/5.0 (Linux; Android 11; moto g power (2022)) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36' },
                  { name: 'desktop', w: 1350, h: 940, m: false, ua: 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36' } ];
  for (const v of views) for (const url of pages) {
    const ctx = await b.createBrowserContext(); const p = await ctx.newPage();
    await p.setUserAgent(v.ua); await p.setViewport({ width: v.w, height: v.h, isMobile: v.m, hasTouch: v.m, deviceScaleFactor: 1 });
    await p.goto(url, { waitUntil: 'load' }); await new Promise(r => setTimeout(r, 3000));
    await p.evaluate(async () => { window.scrollTo(0, document.body.scrollHeight); await new Promise(r => setTimeout(r, 1200)); window.scrollTo(0, 0); await new Promise(r => setTimeout(r, 800)); });
    const hits = await p.evaluate(list => list.filter(s => { try { return !!document.querySelector(s); } catch (e) { return true; } }), list);
    hits.forEach(h => matched.add(h)); console.log(v.name, url, 'matched', hits.length, 'total', matched.size);
    await ctx.close();
  }
  await b.close();
  fs.mkdirSync(outDir, { recursive: true });
  for (const f of files) {
    const crit = parsed[f].clone();
    const isCritRule = r => r.selectors.some(s => matched.has(strip(s)));
    crit.walkRules(r => { if (r.parent.type === 'atrule' && /keyframes/i.test(r.parent.name)) return; if (!isCritRule(r)) r.remove(); });
    const prune = root => { let changed = true; while (changed) { changed = false; root.walkAtRules(a => { if (!KEEP_AT.test(a.name) && a.nodes && a.nodes.length === 0) { a.remove(); changed = true; } }); } };
    prune(crit);
    const base = f.replace(/\.min\.css$/, '');
    const write = (n, root) => { const css = root.toString(); fs.writeFileSync(path.join(outDir, n), css); return [css.length, zlib.gzipSync(css).length]; };
    const orig = fs.readFileSync(path.join(srcDir, f), 'utf8');
    console.log(f, 'orig', orig.length, zlib.gzipSync(orig).length, 'critical', write(base + '.critical.min.css', crit));
  }
})();
