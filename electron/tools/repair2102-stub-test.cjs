/* BUILD 2102 locks: real Poster DOM + scan fixes. */
const fs = require('fs'), assert = require('assert'), path = require('path');
const R = p => fs.readFileSync(path.join(__dirname, '..', p), 'utf8');
const css = R('renderer/app.css'), app = R('renderer/app.js'), main = R('main.js');
const idx = R('renderer/index.html');
const t = JSON.parse(R('renderer/templates.json'));
const pkg = JSON.parse(R('package.json'));
assert.strictEqual(pkg.emberBuild, 2109, 'emberBuild 2109'); /* BUILD 2109 pin */
// Real Poster DOM, not a CSS layer
assert(t.home.includes('poster-city') && t.home.includes('poster-ring') && t.home.includes('poster-bottombar'), 'home giant city + ring + bottom bar');
assert(t.v2ray.includes('XRAY FEATURES') && t.v2ray.includes('poster-features'), 'v2ray third column');
assert(t.mozilla.includes('poster-ring') && t.lantern.includes('poster-ring'), 'mozilla/lantern ring');
assert((t.settings.match(/poster-setrow/g) || []).length === 6, 'settings 6 poster rows');
for (const k in t) {
  assert(t[k].includes('pnum') && t[k].includes('assets/logo.png'), k + ' numbered nav + shield');
  assert(t[k].indexOf('>01<') < t[k].indexOf('>02<') && t[k].indexOf('>02<') < t[k].indexOf('>03<'), k + ' nav order');
}
assert(app.includes('poster-acctrow') && app.includes('account-licences'), 'account poster rows');
assert(css.includes('BUILD 2102 Poster') && css.includes('map_backdrop_home.webp'), 'poster css + fixed map');
assert(!css.slice(css.indexOf('BUILD 2102')).includes('backdrop-filter:'), 'no backdrop-filter');
assert(!css.includes('infinite'), 'no infinite blink');
// Nav below drag strip, clickable; brand home
assert(css.includes('#win-dragstrip{height:52px'), 'drag strip only top band');
assert(css.includes('-webkit-app-region:no-drag'), 'nav no-drag');
// Unproven never full orange; disconnect orange outline
assert(css.includes('#route-connect.unproven{background:transparent!important;color:var(--amber)'), 'unproven amber outline');
assert(css.includes('#route-connect.lit{background:transparent!important;color:var(--orange)'), 'disconnect orange outline');
assert(app.includes('paintPoster2102') && app.includes("ring.classList.toggle('lit', w2 === 'connected')"), 'ring lit only connected');
// Plain ping
assert(app.includes('pingplain') && !app.includes('pingchip'), 'plain coloured ping, no chip');
// Boot splash + defer + early paint
assert(idx.includes('boot-splash') && idx.includes('script defer'), 'boot loading + defer');
assert(app.includes('__emberRehydratePromise'), 'decrypt deferred behind first paint');
// A11y dialog trap + stale aria
assert(app.includes('aria-modal') && app.includes('focus trap'), 'dialog focus trap');
assert(app.includes('ariaObserver2102'), 'aria follows class');
// Scale floor + scroll
assert(app.includes('the stage IS the window') /* BUILD 2109: letterbox retired, fluid stage */, 'fitStage fluid, no letterbox');
// Security
assert(main.includes("parsedPath === '/api/locations/ping'"), 'mozilla dashboard allowlist');
assert(main.includes('key class not allowed in bulk read'), 'vault bulk allowlist');
assert(app.includes('unauthenticated proxy'), 'LAN no-password refused');
assert(main.includes('no downgrade') && main.includes('lastUpdateOffer2102'), 'update tied to check + downgrade guard');
assert(main.includes('Range') && main.includes('resumeFrom2102'), 'update resume');
assert(main.includes('promises.statfs'), 'disk space both volumes');
// Installer fail-closed
const fetchPs = fs.readFileSync(path.join(__dirname, '..', '..', 'scripts/fetch-windows-sidecars.ps1'), 'utf8');
const buildPs = fs.readFileSync(path.join(__dirname, '..', '..', 'scripts/build-windows.ps1'), 'utf8');
assert(fetchPs.includes('ciadpi build failed — refusing'), 'ciadpi fail-closed');
assert(buildPs.includes("'zapret', 'ciadpi.exe'") && buildPs.includes("'required'), # BUILD 2102"), 'ciadpi required');
assert(fetchPs.includes('14.30') && fetchPs.includes('Get-FileHash'), 'vcruntime pinned');
const iss = fs.readFileSync(path.join(__dirname, '..', '..', 'app/windows/installer/firefox-vpn.iss'), 'utf8');
assert(iss.includes('build {#BuildNumber}') && iss.includes('ExtraDiskSpaceRequired'), 'programs build + disk space');
// Logo transparent
const logo = fs.readFileSync(path.join(__dirname, 'renderer/assets/logo.png'.replace('renderer/', '../renderer/')));
assert(logo.length > 1000, 'logo present');
console.log('repair2102 OK');
