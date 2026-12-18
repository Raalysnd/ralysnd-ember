'use strict';
/* AUDIT 2094 perf lane A — H5/H6/M3/M4/M5/M11/L1/L3.
 * H5: pinned Lantern adapter read = ONE GetIfEntry2 (identity
 * re-verified), sweep only to (re-)identify; killswitch arm
 * pins from the resolver's row (no second sweep); sweep
 * reuses one row buffer.
 * H6: vault backup decrypts only never-proven ciphertexts;
 * secretSetMany dedup fingerprint fast path.
 * M3: paintHome one groups fetch + id->group map + top-3.
 * M4: ping configs built/dispatched chunk-interleaved with
 * yields; build failures held pending until first dispatch.
 * M5: clash totals extracted host-side; renderer regex path.
 * M11: Mozilla log retain caps while iterating.
 * L1: Lantern week chart signature-skip + single pass.
 * L3: chunked yielding state stringify, JSON-equivalent. */
const fs = require('fs');
const path = require('path');
const electronDir = path.join(__dirname, '..');
const hostDir = path.join(electronDir, 'host');
const read = (p) => fs.readFileSync(path.join(electronDir, p), 'utf8').replace(/\r\n/g, '\n');
let pass = 0, fail = 0;
function check(name, cond, extra) {
  if (cond) { pass++; console.log('  ok   ' + name); }
  else { fail++; console.log('  FAIL ' + name + (extra ? ' :: ' + extra : '')); }
}
/* Extract a top-level function by name, skipping strings,
 * comments and regex-ish slashes well enough for main.js. */
function extractFn(src, name) {
  let start = src.indexOf('function ' + name + '(');
  if (start >= 6 && src.slice(start - 6, start) === 'async ') start -= 6;
  if (start < 0) throw new Error(name + ' not found');
  let i = src.indexOf('{', start), depth = 0;
  for (; i < src.length; i++) {
    const c = src[i], n = src[i + 1];
    if (c === '/' && n === '/') { while (i < src.length && src[i] !== '\n') i++; continue; }
    if (c === '/' && n === '*') { i = src.indexOf('*/', i) + 1; continue; }
    if (c === "'" || c === '"' || c === '`') {
      i++;
      while (i < src.length && src[i] !== c) { if (src[i] === '\\') i++; i++; }
      continue;
    }
    if (c === '{') depth++;
    else if (c === '}' && --depth === 0) return src.slice(start, i + 1);
  }
  throw new Error('unbalanced ' + name);
}
function segment(src, from, to) {
  const a = src.indexOf(from), b = src.indexOf(to, a + 1);
  if (a < 0 || b < 0) throw new Error('segment ' + from + ' .. ' + to);
  return src.slice(a, b);
}

async function main() {
  const mainSrc = read('main.js');
  const appSrc = read('renderer/app.js');
  const subsSrc = read('renderer/v2ray-subs.js');
  const ctrlSrc = read('renderer/controllers.js');
  const intSrc = read('host/integration.js');

  /* ---------- H5: tun-manager row + sweep buffer reuse ---------- */
  const tm = require(path.join(hostDir, 'tun-manager'));
  const rowBuf = Buffer.alloc(1368);
  rowBuf.writeUInt32LE(9, 8);
  rowBuf.write('Lantern', 28, 'utf16le');
  rowBuf.write('Wintun', 542, 'utf16le');
  rowBuf.writeBigUInt64LE(9000n, tm.IF_ROW2_IN_OCTETS_OFF);
  rowBuf.writeBigUInt64LE(5000n, tm.IF_ROW2_OUT_OCTETS_OFF);
  const parsed = tm.parseIfRow(rowBuf);
  check('H5 parseIfRow carries identity + counters',
    parsed.index === 9 && parsed.alias === 'Lantern' && parsed.up === 5000 && parsed.down === 9000,
    JSON.stringify(parsed));
  let ffiCalls = 0;
  const seenBuffers = new Set();
  const fakeKoffi = {
    load: () => ({
      func: () => (row) => {
        ffiCalls++; seenBuffers.add(row);
        const idx = row.readUInt32LE(8);
        if (idx !== 9) return 1168; // not found
        rowBuf.copy(row);
        return 0;
      },
    }),
  };
  const adapterRow = tm.win32AdapterRow({ koffi: fakeKoffi });
  const one = adapterRow(9);
  check('H5 adapterRow = one FFI call, identity+counters',
    ffiCalls === 1 && one.alias === 'Lantern' && one.up === 5000, 'calls=' + ffiCalls);
  check('H5 adapterRow unknown index fails soft null', adapterRow(77) === null);
  ffiCalls = 0; seenBuffers.clear();
  const table = tm.win32AdapterTable({ koffi: fakeKoffi, sweepMax: 64 })();
  check('H5 sweep finds adapter, reuses ONE row buffer',
    table.length === 1 && table[0].index === 9 && ffiCalls === 64 && seenBuffers.size === 1,
    'rows=' + table.length + ' calls=' + ffiCalls + ' buffers=' + seenBuffers.size);

  /* ---------- H5: integration pinned fast path ---------- */
  const { createSvcRouter, resolveKillSwitchTarget } = require(path.join(hostDir, 'integration'));
  const { createCorePaths } = require(path.join(hostDir, 'core-paths'));
  const corePaths = createCorePaths('C:\\Ember');
  let tableRows = [{ index: 1, alias: 'Wi-Fi', description: '' }];
  let sweeps = 0, rowReads = 0, armedWith = null;
  let pinnedRow = { index: 9, alias: 'Lantern', description: '', up: 111, down: 222 };
  const router = createSvcRouter({
    managers: {
      tun: { ifIndex: 0 },
      lantern: {
        async start() { tableRows = [...tableRows, { index: 9, alias: 'Lantern', description: '' }]; return {}; },
        async stop() { return {}; },
        state() { return { running: false }; },
        async call() { return {}; },
      },
    },
    corePaths,
    ifTable: () => { sweeps++; return tableRows; },
    adapterBytes: (i) => ({ up: 5000, down: 9000, ok: i === 9 }),
    adapterRow: (i) => { rowReads++; return i === 9 ? pinnedRow : null; },
    killswitchRun: async (verb, t) => { armedWith = t; return { armed: true }; },
  });
  await router('lantern.start', {});
  const sweepsAfterStart = sweeps;
  await router('killswitch.arm', { engine: 'lantern' });
  check('H5 killswitch arm = ONE sweep (pin from resolver row)',
    sweeps === sweepsAfterStart + 1, 'sweeps=' + sweeps + ' afterStart=' + sweepsAfterStart);
  check('H5 helper target shape unchanged (adapterRow stripped)',
    armedWith && armedWith.interfaceIndex === 9 && !('adapterRow' in armedWith),
    JSON.stringify(armedWith));
  const sweepsAfterArm = sweeps;
  const stats1 = await router('lantern.adapterStats', {});
  const stats2 = await router('lantern.adapterStats', {});
  check('H5 pinned stats: counters from single-row read, ZERO sweeps',
    stats1.upBytes === 111 && stats2.downBytes === 222 && sweeps === sweepsAfterArm && rowReads === 2,
    JSON.stringify({ stats1, sweeps, rowReads }));
  /* Identity mismatch on the pinned index -> sweep re-identify
   * (adapter still in table under same identity -> counters
   * via adapterBytes, pin refreshed). */
  pinnedRow = { index: 9, alias: 'Foreign', description: '', up: 1, down: 1 };
  const stats3 = await router('lantern.adapterStats', {});
  check('H5 identity mismatch falls back to sweep, never trusts foreign row',
    sweeps === sweepsAfterArm + 1 && stats3.upBytes === 5000,
    JSON.stringify({ stats3, sweeps }));
  /* Adapter gone entirely -> fail soft + pin-lost latch: arm refuses. */
  tableRows = [{ index: 1, alias: 'Wi-Fi', description: '' }];
  const stats4 = await router('lantern.adapterStats', {});
  check('H5 gone adapter stats fail soft', stats4.ok === false && stats4.interfaceIndex === 0,
    JSON.stringify(stats4));
  let armErr = '';
  try { await router('killswitch.arm', { engine: 'lantern' }); } catch (e) { armErr = String(e.message || e); }
  check('H5 pin-lost latch still refuses arm (fail-closed kept)',
    /no longer present/.test(armErr), armErr);
  const target = resolveKillSwitchTarget('lantern', {
    ifTable: () => [{ index: 1, alias: 'Wi-Fi' }, { index: 9, alias: 'Lantern' }],
    lanternBaseline: new Map([[1, 'Wi-Fi\u0000']]), corePaths,
  });
  check('H5 resolver returns matched adapterRow',
    target.adapterRow && target.adapterRow.index === 9, JSON.stringify(target));

  /* ---------- H6: vault validation selection ---------- */
  const needFn = eval('(' + extractFn(mainSrc, 'vaultValuesNeedingValidation') + ')');
  const validated = new Set(['aaa', 'bbb']);
  check('H6 proven ciphertexts need no re-decrypt',
    JSON.stringify(needFn(['aaa', 'bbb'], validated)) === '[]');
  check('H6 only unproven values decrypt-checked',
    JSON.stringify(needFn(['aaa', 'ccc', 'ddd'], validated)) === '["ccc","ddd"]');
  check('H6 non-string value = shape failure (no backup)',
    needFn(['aaa', 42], validated) === null);
  check('H6 backup uses validation cache + returns verdict',
    mainSrc.includes('vaultValuesNeedingValidation(values, vaultValidatedCiphertexts)') &&
    mainSrc.includes('const preValidated = backupVaultFile();'));
  check('H6 secretSetMany fingerprint fast path before decrypt-compare',
    mainSrc.indexOf('fp.hmac === vaultPlainHmac(value)') <
    mainSrc.indexOf('cur = safeStorage.decryptString', mainSrc.indexOf('function secretSetMany')));
  check('H6 corrupt-flag refresh is stat-gated (no whole-vault reparse per write)',
    segment(mainSrc, 'function refreshVaultCorruptFlag', 'function assertVaultWritable')
      .includes('secretsCache.mtimeMs === st.mtimeMs'));

  /* ---------- M11: retain caps while iterating ---------- */
  const retain = eval('(function(){ const MOZILLA_LOG_MSG_CAP = 2048;\n' +
    extractFn(mainSrc, 'mozillaLogCapMessage') + '\n' +
    extractFn(mainSrc, 'mozillaLogRetain') + '\nreturn mozillaLogRetain; })()');
  const entries = [];
  for (let i = 0; i < 100000; i++) entries.push({ id: i + 1, message: 'line ' + i });
  entries.push({ id: 100001, message: 42 }, null, { id: 5, message: 'old-id newest' });
  const r = retain(entries, 200, 0);
  check('M11 retains newest 200 only, total+cursor exact',
    r.msgs.length === 200 && r.total === 100001 && r.after === 100001 &&
    r.msgs[199] === 'old-id newest' && r.msgs[0] === 'line ' + (100000 - 199),
    JSON.stringify({ len: r.msgs.length, total: r.total, after: r.after, first: r.msgs[0] }));
  const seed = retain(entries, 50, 0);
  check('M11 seed cap 50', seed.msgs.length === 50 && seed.total === 100001);
  check('M11 tick uses retain (no build-all msgs loop)',
    mainSrc.includes('mozillaLogRetain(entries, cap, mozillaLogAfter)') &&
    !mainSrc.includes('msgs.push(mozillaLogCapMessage(e.message))') ||
    mainSrc.includes('msgs.push(mozillaLogCapMessage(e.message));\n  }\n  return { msgs, total, after: cursor };'));

  /* ---------- M5: clash totals extraction ---------- */
  const clashText = eval('(' + extractFn(mainSrc, 'clashTotalsText') + ')');
  const bigClash = JSON.stringify({
    downloadTotal: 123456, uploadTotal: 789,
    connections: Array.from({ length: 5000 }, (_, i) => ({
      metadata: { host: 'secret-host-' + i + '.example.com' }, download: 1, upload: 2 })),
  });
  const totalsOnly = clashText(bigClash);
  check('M5 host extraction returns totals only, no metadata',
    totalsOnly === '{"downloadTotal":123456,"uploadTotal":789}' &&
    !totalsOnly.includes('secret-host'), String(totalsOnly));
  check('M5 missing totals -> null (never raw list)',
    clashText('{"connections":[]}') === null && clashText('garbage') === null);
  check('M5 fetchTextNet routes loopback /connections to totals reader',
    mainSrc.includes("new URL(currentUrl).pathname === '/connections'") &&
    mainSrc.includes('readClashTotalsBody(res, ctl)'));
  const parseSeg = segment(ctrlSrc, 'parseClashTotals(text)', 'async tick()');
  check('M5 renderer regex totals before JSON.parse fallback',
    parseSeg.indexOf('downloadTotal|uploadTotal') > -1 &&
    parseSeg.indexOf('downloadTotal|uploadTotal') < parseSeg.indexOf('JSON.parse(text)'));

  /* ---------- L3: chunked stringify equivalence ---------- */
  const stringifyChunked = eval('(' + extractFn(mainSrc, 'stringifyStateChunked') + ')');
  const bigState = {
    version: 1,
    profiles: Array.from({ length: 5215 }, (_, i) => ({
      id: 'p' + i, name: 'srv "quoted" ' + i, port: 443,
      params: { path: '/x?y={z}', n: i }, skip: undefined })),
    settings: { a: 1, nested: { b: [1, 2, 3] } },
    gone: undefined,
    selectedProfileId: null,
  };
  const chunked = await stringifyChunked(bigState);
  check('L3 chunked output parses deep-equal to whole stringify',
    JSON.stringify(JSON.parse(chunked)) === JSON.stringify(JSON.parse(JSON.stringify(bigState))));
  check('L3 small store one-shot path', await stringifyChunked({ a: 1 }) === '{"a":1}');
  check('L3 async flush uses chunked, quit sync flush unchanged',
    mainSrc.includes('await stringifyStateChunked(stateCache)') &&
    mainSrc.includes('fs.writeFileSync(tmp, JSON.stringify(stateCache));'));

  /* ---------- M3 / L1 / M4 source locks ---------- */
  const homeSeg = segment(appSrc, 'function paintHome()', 'function paintGuardianPanel');
  check('M3 paintHome: one subscriptionGroups() fetch, id->group map, no groupOf scan',
    (homeSeg.match(/S\.subscriptionGroups\(\)/g) || []).length === 1 &&
    homeSeg.includes('groupByProfileId') && !homeSeg.includes('const groupOf'));
  check('M3 stable top-3, no full sort of byId',
    homeSeg.includes('ranked.splice(pos, 0, r)') && !homeSeg.includes('[...byId.values()].sort'));
  const lanternSeg = segment(appSrc, 'function paintLanternSessions()', 'async function toggleConnect');
  check('L1 week chart signature-skip + single-pass aggregates',
    lanternSeg.includes('weekBox.dataset.weekSig === weekSig') &&
    !lanternSeg.includes('closed.filter') && !lanternSeg.includes('const closed'));
  const batchSeg = segment(subsSrc, 'async function pingViaHostBatch', 'async function pingViaRendererPool');
  check('M4 build/dispatch interleaved in slices with yields',
    batchSeg.includes('PING_BUILD_SLICE') && batchSeg.includes('await sleep(0)') &&
    !batchSeg.includes('ordered.forEach'));
  check('M4 build failures pending until first dispatch (no double-count on fallback)',
    batchSeg.includes('pendingBuildFailures') &&
    batchSeg.includes('isMissingRouteError(e)) return null'));
  check('M4 empty final chunk closes host run',
    batchSeg.includes('if (!last || !dispatched) continue;'));

  /* ---------- measurements (printed, bounded) ---------- */
  const N = 5215;
  const profiles = Array.from({ length: N }, (_, i) => ({ id: 'p' + i, ping: 10 + (i % 100) }));
  const groups = [{ name: 'g', profiles: profiles.map((p) => ({ id: p.id, ms: p.ping })) }];
  let t = process.hrtime.bigint();
  for (const x of profiles) groups.find((g) => g.profiles.some((rr) => rr.id === x.id));
  const m3Before = Number(process.hrtime.bigint() - t) / 1e6;
  t = process.hrtime.bigint();
  const gmap = new Map();
  for (const g of groups) for (const rr of g.profiles) if (!gmap.has(rr.id)) gmap.set(rr.id, g);
  for (const x of profiles) gmap.get(x.id);
  const m3After = Number(process.hrtime.bigint() - t) / 1e6;
  console.log('  measure M3 5215: scan ' + m3Before.toFixed(1) + ' ms -> map ' + m3After.toFixed(1) + ' ms');
  /* Timing printed above only — shared-VM noise makes a hard
   * ratio assertion flaky; the shape locks are the gate. */
  t = process.hrtime.bigint();
  JSON.parse(bigClash);
  const clashParse = Number(process.hrtime.bigint() - t) / 1e6;
  t = process.hrtime.bigint();
  clashText(bigClash);
  const clashRegex = Number(process.hrtime.bigint() - t) / 1e6;
  console.log('  measure M5 clash ' + bigClash.length + ' B: parse ' + clashParse.toFixed(2) +
    ' ms -> totals ' + clashRegex.toFixed(2) + ' ms');
  /* Regression lock: the totals regex must stop once both
   * numbers are found — one extra exec() scans the whole
   * connections list and costs more than JSON.parse did. */
  check('M5 totals regex stops at both-found (no whole-body rescan)',
    mainSrc.includes('while ((down === null || up === null) && (m = re.exec(s)))') &&
    ctrlSrc.includes('while ((upFast === null || downFast === null) && (m = re.exec(s)))'));

  console.log('\naudit2094-perf-laneA: ' + pass + ' pass, ' + fail + ' fail');
  if (fail) process.exit(1);
}
main().catch((e) => { console.error(e); process.exit(1); });
