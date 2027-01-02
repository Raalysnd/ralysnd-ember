'use strict';

/**
 * Mozilla host driver — armanlife/firefox-vpn-client, ported to Node.
 *
 * SOURCE: armanlife/firefox-vpn-client @ feb27ff ("1.0.21"), primary reference
 * ~/workspace/ember-app/mozilla-ref/arman. Full delta table:
 * ~/workspace/ember-app/build2060-mozilla-delta.md (BLOCKING GATE).
 *
 * Every function below maps to a named Dart function in the arman sources.
 * The one systematic change is the language: Dart/Flutter -> Node/CommonJS.
 * No arman Electron host exists, so the port is a translation, not a paste.
 * Behaviour (endpoints, bodies, timeouts, ordering, error words) is copied
 * exactly; each function carries its arman anchor in its comment.
 *
 * DELIBERATE NON-COPIES (see delta study §3 for the reason each):
 * - arman HEAD's session-token browser sign-in (POST /api/signin/browser +
 *   sign-in proxy) is FORBIDDEN by flow-contract G1: the vendored core has no
 *   such route and speaks the PKCE-code contract instead. The PKCE start +
 *   answer are implemented (startBrowserSignInPKCE / answerBrowserSignIn).
 * - autoConnect() and autostart are NOT implemented (standing law: defaults
 *   OFF; the owner reported unwanted auto-connect as a PC problem).
 * - delay(), usage(), backup, WARP, edges, relay test, upstream-proxy test,
 *   update download/install, runningPrograms, testDns, testDestination,
 *   routing update, flags: arman-HEAD-only routes absent from the vendored
 *   core. Listed in ARMAN_HEAD_ONLY_NOT_IN_VENDORED_CORE below.
 *
 * PRIVACY: no telemetry, no activity/destination logging. The driver talks
 * only to 127.0.0.1 (the core dashboard). Tokens, passwords, codes and
 * user data are never logged and never returned to the renderer.
 * English strings only; Latin digits only.
 */

const { spawn, execFile } = require('child_process');
const { registerOwnedChild } = require('./owned-pids'); // BUILD 2109 M-ENG1
const fs = require('fs');
const net = require('net');
const path = require('path');

// ---------------------------------------------------------------------------
// Credit (BUILD 2106: neutral engine line; only patterniha is named
// as a source in About/Credits — licences folder unchanged)
// ---------------------------------------------------------------------------

const MOZILLA_CREDIT = Object.freeze({
  engine: 'Mozilla',
  source: '',
  commit: '',
  licence: 'GPL-3.0',
  text: 'Mozilla VPN engine · complete client',
});

// arman: core_api.dart CoreLocator constants + CoreApi timeout classes.
const MOZILLA_ARMAN = Object.freeze({
  tokenFile: 'local-api.token',
  configFile: 'config.json',
  defaultListen: '127.0.0.1:10820',
  defaultPort: 10820,
  defaultSocksPort: 10810,
  timeoutNormalMs: 10 * 1000,
  timeoutSlowMs: 60 * 1000,
  timeoutSlowestMs: 150 * 1000,
  // Binary names are Ember's renames of arman's (arman: 'arman-vpn-core.exe' /
  // 'arman-vpn-tun.exe'). Path shape (folder 'core' beside the app exe) is
  // arman's (core_process.dart:53-65 executableFrom). Delta study P-8 / U-1.
  coreExeName: 'firefox-vpn-core.exe',
  tunExeName: 'firefox-vpn-tun.exe',
  coreFolder: 'core',
  // arman: core_process.dart:165-167 — argv is exactly this.
  coreArgv: Object.freeze(['-app', '-data-dir']),
});

// ---------------------------------------------------------------------------
// Errors (arman: core_api.dart CoreProblem / CoreUnavailable / CoreApiException)
// ---------------------------------------------------------------------------

class MozillaCoreUnavailable extends Error {
  constructor(problem, detail) {
    /* BUILD 2069 (owner PC photo: red raw
     * "notAnswering: http://127.0.0.1:10821: fetch failed"):
     * the user-facing message is named and human; the raw
     * detail stays on .detail for logs/diagnosis. */
    super(problem === 'notAnswering'
      ? 'The Mozilla core did not answer on its local dashboard — it may have stopped. Try connecting again.'
      : (detail ? `${problem}: ${detail}` : problem));
    this.name = 'MozillaCoreUnavailable';
    // One of: starting | notAnswering | refused | portInUse | noCore | exited
    this.problem = problem;
    this.detail = detail || '';
  }
}

class MozillaCoreApiError extends Error {
  /* REPAIR 2093 (rescan 2092 M3): the decoded body rides the
   * error — Go's 409 exit answer is
   * {"exiting":false,"powered_off":true,"error":"the proxy is
   * off, but …"} (dashboard_api.go handleAppExit) and the
   * powered_off FIELD is the contract; folding only .error
   * into the message threw the field away and stop() then
   * regex-searched the message for a word Go never sends. */
  constructor(statusCode, message, body) {
    super(message);
    this.name = 'MozillaCoreApiError';
    this.statusCode = statusCode;
    this.message = message;
    this.body = body && typeof body === 'object' ? body : null;
    this.poweredOff = !!(this.body && this.body.powered_off === true);
  }
}

// ---------------------------------------------------------------------------
// Port helpers (arman: app/lib/core/ports.dart — isFree / findFreePort /
// portOf / withPort; the Dart file was read for these four names only)
// ---------------------------------------------------------------------------

function portOf(listen) {
  if (typeof listen !== 'string') return null;
  const colon = listen.lastIndexOf(':');
  if (colon < 0) return null;
  const port = Number.parseInt(listen.slice(colon + 1), 10);
  return Number.isInteger(port) && port > 0 && port < 65536 ? port : null;
}

function withPort(listen, port) {
  const base = typeof listen === 'string' ? listen : '';
  const colon = base.lastIndexOf(':');
  const host = colon < 0 ? base : base.slice(0, colon);
  return `${host || '127.0.0.1'}:${port}`;
}

// Bind-test: on Windows a refused loopback connect costs ~2 s; a bind test
// answers at once (arman: core_process.dart:72-84 connect() comment).
function isFreePort(port) {
  return new Promise((resolve) => {
    /* BUILD 2070 (S-2): net.listen throws ERR_SOCKET_BAD_PORT
     * SYNCHRONOUSLY for port > 65535 (or <= 0 / non-integer) —
     * the error-event handler never sees it. An out-of-range
     * port is simply not free; port 0 would bind an ephemeral
     * port and falsely report free. */
    if (!Number.isInteger(port) || port < 1 || port > 65535) {
      resolve(false);
      return;
    }
    const server = net.createServer();
    server.once('error', () => resolve(false));
    server.once('listening', () => server.close(() => resolve(true)));
    try {
      server.listen(port, '127.0.0.1');
    } catch {
      resolve(false);
    }
  });
}

async function findFreePort(fromPort) {
  let port = fromPort || MOZILLA_ARMAN.defaultPort;
  let wrapped = false;
  for (let i = 0; i < 200; i += 1) {
    /* BUILD 2070 (S-2): cap the scan at 65535 — crossing it
     * threw a raw ERR_SOCKET_BAD_PORT out of _moveApi instead
     * of the named portInUse below (dashboard at 65530-65534
     * with the rest occupied). Wrap to the default port once,
     * mirroring _moveApi's own wrap, then give up named. An
     * out-of-range fromPort never wraps: named portInUse. */
    if (port > 65535) {
      if (wrapped || fromPort > 65535) break;
      wrapped = true;
      port = MOZILLA_ARMAN.defaultPort;
    }
    if (await isFreePort(port)) return port; // eslint-disable-line no-await-in-loop
    port += 1;
  }
  throw new MozillaCoreUnavailable('portInUse', `no free port above ${fromPort}`);
}

// ---------------------------------------------------------------------------
// CoreLocator (arman: core_api.dart CoreLocator)
// ---------------------------------------------------------------------------

class MozillaCoreLocator {
  // arman: core_api.dart:131-143 dataDir / dataDirFor. Windows branch only:
  // '<exeDir>/user-data'. '--data-dir=<path>' wins.
  static dataDirFor({ args = [], exeDir = '' } = {}) {
    for (const a of args) {
      if (a.startsWith('--data-dir=')) return a.slice('--data-dir='.length);
    }
    return path.join(exeDir, 'user-data');
  }

  // arman: core_api.dart:168-183 listenUri. Wildcard host -> 127.0.0.1.
  static listenUri(listen) {
    let host = '';
    let port = MOZILLA_ARMAN.defaultPort;
    if (typeof listen === 'string' && listen.length > 0) {
      const colon = listen.lastIndexOf(':');
      if (colon < 0) {
        host = listen;
      } else {
        host = listen.slice(0, colon);
        const parsed = Number.parseInt(listen.slice(colon + 1), 10);
        if (Number.isInteger(parsed)) port = parsed;
      }
    }
    if (host.startsWith('[') && host.endsWith(']')) host = host.slice(1, -1);
    /* H10: dashboard is loopback-only, always — a config
     * listen naming another host never aims the local token
     * off-machine. Port is range-checked too. */
    host = '127.0.0.1';
    if (!Number.isInteger(port) || port < 1 || port > 65535) port = MOZILLA_ARMAN.defaultPort;
    return `http://${host}:${port}`;
  }

  // arman: core_api.dart:185-193 dashboardListen. Missing/corrupt -> default.
  static async dashboardListen(dataDir) {
    const config = await MozillaCoreLocator._readConfig(dataDir);
    if (config && config.dashboard && typeof config.dashboard.listen === 'string'
      && config.dashboard.listen.length > 0) {
      return config.dashboard.listen;
    }
    return MOZILLA_ARMAN.defaultListen;
  }

  // arman: core_api.dart:196-213 setDashboardListen. Every other field kept.
  static async setDashboardListen(dataDir, listen) {
    const file = path.join(dataDir, MOZILLA_ARMAN.configFile);
    /* Never wipe a config we could not parse: a corrupt
     * config.json may hold the account; refuse by name.
     * Missing file = fresh config. Write is atomic. */
    let config = {};
    let raw = null;
    try { raw = await fs.promises.readFile(file, 'utf8'); }
    catch (e) { if (!e || e.code !== 'ENOENT') throw e; }
    if (raw !== null) {
      const parsed = JSON.parse(raw); // throws on corrupt — caller names it
      if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
        throw new Error('Mozilla core config.json is not a JSON object — refusing to overwrite it');
      }
      config = parsed;
    }
    if (!config.dashboard || typeof config.dashboard !== 'object') config.dashboard = {};
    const port = portOf(listen);
    config.dashboard.listen = '127.0.0.1:' + (port === null ? MOZILLA_ARMAN.defaultPort : port);
    await fs.promises.mkdir(path.dirname(file), { recursive: true });
    const tmp = file + '.tmp';
    await fs.promises.writeFile(tmp, `${JSON.stringify(config, null, 2)}\n`, 'utf8');
    await fs.promises.rename(tmp, file);
  }

  // arman: core_api.dart:148-166 locate. Missing/empty token -> notAnswering.
  static async locate(dataDir, listenOverride) {
    const tokenPath = path.join(dataDir, MOZILLA_ARMAN.tokenFile);
    let token;
    try {
      token = (await fs.promises.readFile(tokenPath, 'utf8')).trim();
    } catch {
      throw new MozillaCoreUnavailable('notAnswering', tokenPath);
    }
    if (!token) throw new MozillaCoreUnavailable('notAnswering', tokenPath);
    const listen = listenOverride || (await MozillaCoreLocator.dashboardListen(dataDir));
    return { baseUri: MozillaCoreLocator.listenUri(listen), token };
  }

  static async _readConfig(dataDir) {
    try {
      const text = await fs.promises.readFile(
        path.join(dataDir, MOZILLA_ARMAN.configFile), 'utf8');
      const parsed = JSON.parse(text);
      return parsed && typeof parsed === 'object' ? parsed : null;
    } catch {
      return null;
    }
  }
}

// ---------------------------------------------------------------------------
// CoreApi (arman: core_api.dart CoreApi)
// ---------------------------------------------------------------------------

// arman-HEAD-only routes ABSENT from the vendored core (delta study §2/§3.10).
// NOT implemented: calling one would 404 against the shipped core.
//   POST /api/signin/browser (+ /api/signin/browser/proxy) — session-token
//     sign-in, FORBIDDEN by flow-contract G1 (core_api.dart:311-339)
//   POST /api/delay (core_api.dart:390) — no vendored route
//   GET/DELETE /api/usage (core_api.dart:458-466)
//   GET /api/backup, POST /api/backup/inspect|import
//   GET /api/warp, POST /api/warp/test|clear — WARP is Android-only in v2060
//   GET /api/edges — POST /api/relay/test — POST /api/upstream-proxy/test
//   POST /api/update/download|install — updater is a separate workstream
//   GET /api/tun/programs — POST /api/dns/test — POST /api/routing/test
//   POST /api/routing/update — GET /flags/{code}.svg
const ARMAN_HEAD_ONLY_NOT_IN_VENDORED_CORE = Object.freeze([
  'POST /api/signin/browser',
  'POST /api/signin/browser/proxy',
  'DELETE /api/signin/browser/proxy',
  'POST /api/delay',
  'GET /api/usage',
  'DELETE /api/usage',
  'GET /api/backup',
  'POST /api/backup/inspect',
  'POST /api/backup/import',
  'GET /api/warp',
  'POST /api/warp/test',
  'POST /api/warp/clear',
  'GET /api/edges',
  'POST /api/relay/test',
  'POST /api/upstream-proxy/test',
  'POST /api/update/download',
  'POST /api/update/install',
  'GET /api/tun/programs',
  'POST /api/dns/test',
  'POST /api/routing/test',
  'POST /api/routing/update',
  'GET /flags/{code}.svg',
]);

function encodeSegment(s) {
  return encodeURIComponent(String(s));
}

class MozillaCoreApi {
  constructor(endpoint) {
    this.endpoint = endpoint; // { baseUri, token }
  }

  static async locate(dataDir) {
    return new MozillaCoreApi(await MozillaCoreLocator.locate(dataDir));
  }

  // arman: core_api.dart:227-240 _json + :739-742 (the 415 rule, quoted in the
  // delta study T-1): "The core takes a state change only as JSON (415
  // otherwise), so every request but a read carries a body, {} when it has
  // none." Every request carries X-Local-Token; loopback is direct by
  // definition (no proxy is configured anywhere in this driver).
  async _json(method, reqPath, body, timeoutMs = MOZILLA_ARMAN.timeoutNormalMs) {
    const url = this.endpoint.baseUri.replace(/\/$/, '') + reqPath;
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), timeoutMs);
    try {
      const headers = {
        'X-Local-Token': this.endpoint.token,
        Accept: 'application/json',
      };
      let payload = null;
      // GET sends no body; every other method sends a JSON body, {} if none.
      if (method !== 'GET') {
        payload = body === undefined || body === null ? {} : body;
        headers['Content-Type'] = 'application/json';
      }
      const res = await fetch(url, {
        method,
        headers,
        body: payload === null ? undefined : JSON.stringify(payload),
        signal: controller.signal,
        redirect: 'manual',
      });
      /* REPAIR 2094 final5 L-4: cap the response at the
       * driver boundary. res.text() buffered and JSON.parse
       * walked an unbounded body — a broken/hostile core
       * answering /api/logs with a multi-million-entry array
       * froze the main thread in one parse. Stream with a
       * byte cap (the real ring is 2000 entries x 2 KB, so
       * 8 MB is generous headroom for every route) and abort
       * past it; logs() additionally caps entry count. */
      const MAX_RESPONSE_BYTES = 8 * 1024 * 1024;
      let text = '';
      if (res.body && typeof res.body.getReader === 'function') {
        const reader = res.body.getReader();
        const decoder = new TextDecoder();
        let total = 0;
        for (;;) {
          const { done, value } = await reader.read();
          if (done) break;
          total += value.byteLength;
          if (total > MAX_RESPONSE_BYTES) {
            try { await reader.cancel(); } catch {}
            throw new MozillaCoreUnavailable('notAnswering',
              'oversized answer from the Mozilla core (>8 MB) — refused');
          }
          text += decoder.decode(value, { stream: true });
        }
        text += decoder.decode();
      } else {
        text = await res.text();
        if (text.length > MAX_RESPONSE_BYTES) {
          throw new MozillaCoreUnavailable('notAnswering',
            'oversized answer from the Mozilla core (>8 MB) — refused');
        }
      }
      let decoded = null;
      if (text) {
        try {
          decoded = JSON.parse(text);
        } catch {
          throw new MozillaCoreUnavailable('notAnswering', 'unreadable answer');
        }
      }
      if (res.status >= 400) {
        const message = decoded && typeof decoded.error === 'string'
          ? decoded.error
          : `HTTP ${res.status}`;
        throw new MozillaCoreApiError(res.status, message, decoded);
      }
      return decoded && typeof decoded === 'object' ? decoded : {};
    } catch (err) {
      if (err instanceof MozillaCoreApiError || err instanceof MozillaCoreUnavailable) throw err;
      if (err && err.name === 'AbortError') {
        throw new MozillaCoreUnavailable('notAnswering', `${this.endpoint.baseUri}: timeout`);
      }
      throw new MozillaCoreUnavailable('notAnswering', `${this.endpoint.baseUri}: ${err.message || err}`);
    } finally {
      clearTimeout(timer);
    }
  }

  // --- status / accounts (arman: core_api.dart:243-266) ---
  status() { return this._json('GET', '/api/status'); }
  accounts() { return this._json('GET', '/api/accounts'); }
  test() { return this._json('POST', '/api/test', {}, MOZILLA_ARMAN.timeoutSlowMs); }
  restartProxy() { return this._json('POST', '/api/proxy/restart', {}); }
  activateAccount(id) { return this._json('POST', `/api/accounts/${encodeSegment(id)}/activate`, {}); }
  setAccountEnabled(id, enabled) {
    return this._json('POST', `/api/accounts/${encodeSegment(id)}/enabled`, { enabled });
  }
  refreshAccount(id) {
    return this._json('POST', `/api/accounts/${encodeSegment(id)}/refresh`, {}, MOZILLA_ARMAN.timeoutSlowMs);
  }
  // DELETE carries the {} JSON body too — the 415 rule (2052 culprit 2).
  removeAccount(id) { return this._json('DELETE', `/api/accounts/${encodeSegment(id)}`); }
  setAccountOrder(ids) { return this._json('POST', '/api/accounts/order', { ids }); }

  // --- sign-in (arman: core_api.dart:300-357; signin_dialog.dart) ---
  // Password mode: the password goes only to the core on loopback; the
  // driver keeps no copy (core_api.dart:300-307).
  startSignInPassword(email, password) {
    return this._json('POST', '/api/signin', { email, password });
  }
  // Re-sign-in with the stored password; 409 when the core has none.
  startSignInAgain(accountId) {
    return this._json('POST', '/api/signin', { account_id: accountId });
  }
  // EMBER PKCE browser start (frozen contract, flow-contract §2 Step 1).
  // NOT arman's session-token startBrowserSignIn (forbidden, G1).
  startBrowserSignInPKCE() {
    return this._json('POST', '/api/signin', { browser: true });
  }
  signInState(id) { return this._json('GET', `/api/signin/${encodeSegment(id)}`); }
  answerSignIn(id, value) {
    return this._json('POST', `/api/signin/${encodeSegment(id)}`, { value });
  }
  // EMBER PKCE browser answer (frozen contract, flow-contract §2 Step 3):
  // {code, state} on success, {error} when FxA returned one.
  answerBrowserSignIn(id, result) {
    const body = result && result.error
      ? { error: result.error }
      : { code: result.code, state: result.state };
    return this._json('POST', `/api/signin/${encodeSegment(id)}/browser`, body);
  }
  // DELETE carries the {} JSON body — the 415 rule. Called ONLY on a
  // deliberate user act (delta study S-5); never on start/poll/error.
  cancelSignIn(id) { return this._json('DELETE', `/api/signin/${encodeSegment(id)}`); }

  // --- settings / system proxy / power (arman: core_api.dart:360-415) ---
  async settings() {
    const view = await this._json('GET', '/api/settings');
    if (!view || typeof view.config !== 'object') {
      throw new MozillaCoreApiError(500, 'settings without config');
    }
    return view.config;
  }
  saveSettings(config) { return this._json('PUT', '/api/settings', { config }); }
  setSystemProxy(mode) { return this._json('POST', '/api/system-proxy', { mode }); }
  setPower(on) { return this._json('POST', '/api/power', { on }); }
  // NOTE: autoConnect() ({on:true, auto:true}) is DELIBERATELY ABSENT.
  // Standing law: auto-connect defaults OFF (delta study G-3).
  retry() { return this._json('POST', '/api/retry', {}); }
  exitCore() { return this._json('POST', '/api/app/exit', {}); }
  openFolder() { return this._json('POST', '/api/open-folder', {}); }

  // --- dashboard link, diagnostics only (arman: core_api.dart:389) ---
  async loginLink() {
    const answer = await this._json('POST', '/api/session/link', {});
    const linkPath = answer && answer.path;
    if (typeof linkPath !== 'string' || linkPath.length === 0) {
      throw new MozillaCoreUnavailable('notAnswering', 'no sign-in link');
    }
    return this.endpoint.baseUri.replace(/\/$/, '') + linkPath;
  }

  // --- locations (arman: core_api.dart:537-538, 629-631) ---
  locations() { return this._json('GET', '/api/locations'); }
  setLocation(country) { return this._json('POST', '/api/location', { country }); }

  // --- bootstrap (EMBER-ONLY routes, vendored core; arman has no bootstrap:
  // delta study §3.5 B-1). ONLY {socks} or {relay:true} is ever sent; a bare
  // {} is NEVER sent — the core refuses it with 400 (delta2049 D2).
  prepareBootstrap(body) {
    return this._json('POST', '/api/bootstrap/prepare', body, MOZILLA_ARMAN.timeoutSlowMs);
  }
  saveBootstrapRelay(url, key) {
    return this._json('POST', '/api/bootstrap/relay', { url, key });
  }

  // --- ping, streamed (arman: core_api.dart:551-627 pingLocationsLive) ---
  // Request shape verbatim: {codes, fresh, stream:true}, separate
  // connection, closing it stops the test in the core.
  // EVENT SHAPE: the VENDORED core streams each LocationPing as a RAW JSON
  // object and ends with {"done":true,"pinged_at","measured"} (vendored
  // dashboard_api.go handleLocationPing). Arman HEAD instead envelopes
  // {type:"start"|"location"|"result"|"error"} — accepted defensively below,
  // but the primary shape is the vendored one (delta study §5-D1).
  // onEvent(location) is called per location as its result lands.
  // Resolves {done:true, pingedAt, measured} on stream end.
  // cancel() aborts the fetch (closes the connection, stops the test).
  pingLocationsLive(codes, { fresh = false, onEvent = null } = {}) {
    const controller = new AbortController();
    const startedAt = Date.now();
    const overallTimer = setTimeout(() => controller.abort(), MOZILLA_ARMAN.timeoutSlowestMs);
    let settled = false;
    const finish = (value) => {
      if (settled) return;
      settled = true;
      clearTimeout(overallTimer);
      return value;
    };
    const run = (async () => {
      const url = `${this.endpoint.baseUri.replace(/\/$/, '')}/api/locations/ping`;
      let res;
      try {
        // arman: .timeout(_normal) to open the request.
        const openTimer = setTimeout(() => controller.abort(), MOZILLA_ARMAN.timeoutNormalMs);
        try {
          res = await fetch(url, {
            method: 'POST',
            headers: {
              'X-Local-Token': this.endpoint.token,
              'Content-Type': 'application/json',
              Accept: 'application/json',
            },
            body: JSON.stringify({ codes, fresh, stream: true }),
            signal: controller.signal,
            redirect: 'manual',
          });
        } finally {
          clearTimeout(openTimer);
        }
      } catch (err) {
        if (err && err.name === 'AbortError') {
          throw new MozillaCoreUnavailable('notAnswering', `${this.endpoint.baseUri}: timeout`);
        }
        throw new MozillaCoreUnavailable('notAnswering', `${this.endpoint.baseUri}: ${err.message || err}`);
      }
      if (res.status !== 200) {
        const text = await res.text().catch(() => '');
        let message = `HTTP ${res.status}`;
        let parsedBody = null;
        try {
          const parsed = JSON.parse(text);
          if (parsed && typeof parsed === 'object') parsedBody = parsed;
          if (parsed && typeof parsed.error === 'string') message = parsed.error;
        } catch { /* Not JSON: the status says enough. */ }
        throw new MozillaCoreApiError(res.status, message, parsedBody);
      }
      if (!res.body) return finish({ done: true, pingedAt: null, measured: 0 });
      const reader = res.body.getReader();
      const decoder = new TextDecoder();
      let buffer = '';
      let measured = 0;
      let pingedAt = null;
      try {
        for (;;) {
          // arman: .timeout(_slow) between records — one location tried a
          // second time gives up within a minute.
          const readPromise = reader.read();
          let lineTimer = null;
          const lineTimeout = new Promise((_, reject) => {
            lineTimer = setTimeout(() => reject(new Error('ping line timeout')), MOZILLA_ARMAN.timeoutSlowMs);
          });
          const { done, value } = await Promise.race([readPromise, lineTimeout])
            .finally(() => { if (lineTimer !== null) clearTimeout(lineTimer); });
          if (Date.now() - startedAt > MOZILLA_ARMAN.timeoutSlowestMs) {
            throw new MozillaCoreUnavailable('notAnswering', `${this.endpoint.baseUri}: timeout`);
          }
          if (done) break;
          buffer += decoder.decode(value, { stream: true });
          let newline = buffer.indexOf('\n');
          while (newline >= 0) {
            const line = buffer.slice(0, newline).trim();
            buffer = buffer.slice(newline + 1);
            if (line) {
              const event = JSON.parse(line);
              if (event && event.done === true) {
                pingedAt = event.pinged_at || null;
                measured = typeof event.measured === 'number' ? event.measured : measured;
                return finish({ done: true, pingedAt, measured });
              }
              if (event && event.type === 'error') {
                throw new MozillaCoreApiError(0, event.error || 'delay test failed');
              }
              if (event && event.type === 'result' && event.result) {
                // arman-HEAD envelope: whole result last.
                return finish({
                  done: true,
                  pingedAt: event.result.pinged_at || null,
                  measured: Array.isArray(event.result.locations) ? event.result.locations.length : measured,
                });
              }
              const location = event && event.type === 'location' ? event.location : event;
              if (location && typeof location.code === 'string') {
                measured += 1;
                if (typeof onEvent === 'function') onEvent(location);
              }
            }
            newline = buffer.indexOf('\n');
          }
        }
      } catch (err) {
        if (err instanceof MozillaCoreApiError || err instanceof MozillaCoreUnavailable) throw err;
        if (err && err.name === 'AbortError') {
          throw new MozillaCoreUnavailable('notAnswering', `${this.endpoint.baseUri}: timeout`);
        }
        if (err && err.message === 'ping line timeout') {
          // Stop the test in the core: close the connection.
          try { controller.abort(); } catch { /* already closed */ }
          throw new MozillaCoreUnavailable('notAnswering', 'The delay test connection ended unexpectedly.');
        }
        throw err;
      } finally {
        try { reader.releaseLock(); } catch { /* already closed */ }
      }
      return finish({ done: true, pingedAt, measured });
    })();
    // The overall timer is cleared on every exit path (success, error, or
    // caller cancel); a failed ping must not leave a 150 s timer behind.
    run.then(
      () => clearTimeout(overallTimer),
      () => clearTimeout(overallTimer),
    );
    run.catch(() => { /* the caller's await observes the rejection */ });
    return {
      promise: run,
      cancel: () => { controller.abort(); clearTimeout(overallTimer); },
    };
  }

  // --- logs / connections / routing (arman: core_api.dart:634-693, 703-716) ---
  // Logs replace the deleted file tailer (delta study M-3).
  async logs(after) {
    const view = await this._json('GET', `/api/logs?after=${Number(after) || 0}`);
    const entries = Array.isArray(view.entries) ? view.entries : [];
    /* L-4 entry cap: newest 1000 only (the host tick emits
     * at most 200; the cursor still advances past the
     * dropped older entries because the newest carry the
     * highest ids). */
    return entries.length > 1000 ? entries.slice(-1000) : entries;
  }
  async connections() {
    const view = await this._json('GET', '/api/connections');
    return Array.isArray(view.connections) ? view.connections : [];
  }
  clearConnections() { return this._json('DELETE', '/api/connections'); }
  routing() { return this._json('GET', '/api/routing'); }
}

// ---------------------------------------------------------------------------
// CoreProcess (arman: core_process.dart CoreProcess)
// ---------------------------------------------------------------------------

class MozillaCoreProcess {
  constructor({ executable, dataDir, killAdoptedCore }) {
    this.executable = executable;
    this.dataDir = dataDir;
    /* REPAIR 2093 (rescan 2092 L4): best-effort kill seam for
     * an adopted core whose API/token cannot be read — the
     * host wires its exact-image-path process seam; absent =
     * stop() can only fail honestly (never claim success). */
    this._killAdoptedCore = typeof killAdoptedCore === 'function' ? killAdoptedCore : null;
    this._process = null;
    this._running = false;
    this._startedAt = null;
    this._failedFast = false;
    this._appError = null;
    this._stderrFirst = [];
    this._stderrLast = [];
    this._apiMoves = 0;
    this._connectFlight = null; // H14 single-flight
  }

  get owned() { return this._process !== null && this._running; }

  // BUILD 2060 integration: the host's proc.state shape for a
  // driver-owned core carries the child pid (null when not owned).
  get pid() { return this._process ? this._process.pid : null; }

  get _stderrDetail() {
    const parts = [
      ...this._stderrFirst,
      ...(this._stderrLast.length > 0 ? ['...'] : []),
      ...this._stderrLast,
    ];
    return parts.join(' ');
  }

  // arman: core_process.dart:72-143 connect(). Throws CoreUnavailable with
  // problem 'starting' until the core is ready; returns the api once its
  // status answers. The caller polls (the controller's 250 ms quick retry).
  async connect() {
    /* H14: concurrent connect() calls share one flight — two
     * racing starts orphaned a detached core. */
    if (this._connectFlight) return this._connectFlight;
    const flight = this._connectOnce();
    this._connectFlight = flight;
    try { return await flight; }
    finally { if (this._connectFlight === flight) this._connectFlight = null; }
  }

  async _connectOnce() {
    // Windows takes about two seconds to refuse a connection to a loopback
    // port nobody listens on; a bind test answers at once.
    const listen = await MozillaCoreLocator.dashboardListen(this.dataDir);
    const port = portOf(listen);
    if (port !== null && (await isFreePort(port))) {
      if (this._running) throw new MozillaCoreUnavailable('starting');
      if (!this._failedFast) {
        if (!fs.existsSync(this.executable)) {
          throw new MozillaCoreUnavailable('noCore', this.executable);
        }
        await this._start();
        throw new MozillaCoreUnavailable('starting');
      }
    }
    try {
      const api = await MozillaCoreApi.locate(this.dataDir);
      try {
        await api.status();
        return api;
      } catch (err) {
        if (err instanceof MozillaCoreUnavailable) throw err;
        throw err;
      }
    } catch (err) {
      if (err instanceof MozillaCoreUnavailable) {
        // Nothing answers: start the core below.
      } else if (err instanceof MozillaCoreApiError) {
        // Something else answers at the address: another program, or
        // another copy's core. The API moves; failing that, the user is asked.
        if (await this._moveApi()) throw new MozillaCoreUnavailable('starting');
        throw new MozillaCoreUnavailable('refused', listen);
      } else {
        throw err;
      }
    }
    if (this._running) {
      // Started and still coming up; the next poll tries again.
      throw new MozillaCoreUnavailable('starting');
    }
    if (this._failedFast) {
      // It stopped right after starting: report why instead of looping.
      const error = this._appError;
      // Its API's port is held, or Windows keeps it for itself (WSL and
      // Docker reserve ranges); nothing of ours answers there.
      if (error?.code === 'dashboard_port_in_use'
        || (port !== null && !(await isFreePort(port)))) {
        if (await this._moveApi()) throw new MozillaCoreUnavailable('starting');
      }
      if (error !== null && error !== undefined && error.code === 'dashboard_port_in_use') {
        throw new MozillaCoreUnavailable('portInUse', error.detail);
      }
      throw new MozillaCoreUnavailable('exited', (error && error.detail) || this._stderrDetail);
    }
    if (!fs.existsSync(this.executable)) {
      throw new MozillaCoreUnavailable('noCore', this.executable);
    }
    await this._start();
    throw new MozillaCoreUnavailable('starting');
  }

  // arman: core_process.dart:145-147 retryNow.
  retryNow() { this._failedFast = false; }

  // arman: core_process.dart:151-183 _moveApi. At most 3 moves per run.
  async _moveApi() {
    if (this._apiMoves >= 3) return false;
    this._apiMoves += 1;
    const listen = await MozillaCoreLocator.dashboardListen(this.dataDir);
    /* BUILD 2069: a move must MOVE. findFreePort(current)
     * returns the current port itself when it is momentarily
     * free, burning one of the 3 moves and re-aiming the
     * dashboard at the same held port (owner PC: dashboard
     * settled on 10821, then died). Start above current. */
    const cur = portOf(listen) || MOZILLA_ARMAN.defaultPort;
    const port = await findFreePort(cur >= 65535 ? MOZILLA_ARMAN.defaultPort : cur + 1);
    await MozillaCoreLocator.setDashboardListen(this.dataDir, withPort(listen, port));
    this._failedFast = false;
    return true;
  }

  // arman: core_process.dart:185-235 _start.
  async _start() {
    if (this._running && this._process) return; // never double-spawn
    this._stderrFirst = [];
    this._stderrLast = [];
    this._appError = null;
    this._startedAt = Date.now();
    // On Windows detachedWithStdio: no console window for the
    // console-subsystem core, and stdin stays a pipe that closes when this
    // process ends. Elsewhere a plain child, which the app reaps.
    const child = spawn(
      this.executable,
      [...MOZILLA_ARMAN.coreArgv, this.dataDir],
      {
        detached: process.platform === 'win32',
        windowsHide: true,
        cwd: require('path').dirname(this.executable), // BUILD 2069 variant-analysis: core-folder cwd
        stdio: ['pipe', 'ignore', 'pipe'],
      },
    );
    this._process = child;
    registerOwnedChild(child); /* BUILD 2109 M-ENG1 */
    this._running = true;
    child.on('error', () => {
      if (this._process !== child) return;
      this._running = false;
      this._failedFast = true;
    });
    if (child.stdin && typeof child.stdin.on === 'function') {
      child.stdin.on('error', () => { /* core died; exit handler records it */ });
    }
    /* REPAIR 2091 (Medium 8): the stderr buffer was unbounded
     * and re-sliced per line (O(n²) on a flooding core, main-
     * thread lag). Cap the pending partial line and scan with
     * an offset, compacting once per chunk. */
    let stderrBuffer = '';
    const STDERR_PENDING_CAP = 64 * 1024;
    child.stderr.setEncoding('utf8');
    child.stderr.on('data', (chunk) => {
      stderrBuffer += chunk;
      let start = 0;
      let newline = stderrBuffer.indexOf('\n', start);
      while (newline >= 0) {
        const line = stderrBuffer.slice(start, newline).replace(/\r$/, '');
        start = newline + 1;
        if (line.startsWith('app-error: ')) {
          const rest = line.slice('app-error: '.length);
          const space = rest.indexOf(' ');
          this._appError = space < 0
            ? { code: rest, detail: '' }
            : { code: rest.slice(0, space), detail: rest.slice(space + 1) };
        }
        // The first lines carry a crash's reason; the last carry what it
        // was doing when it stopped. The middle of a stack is the part
        // nobody needs.
        const kept = line.length > 2000 ? line.slice(0, 2000) + '…' : line;
        if (this._stderrFirst.length < 6) {
          this._stderrFirst.push(kept);
        } else {
          this._stderrLast.push(kept);
          if (this._stderrLast.length > 4) this._stderrLast.shift();
        }
        newline = stderrBuffer.indexOf('\n', start);
      }
      stderrBuffer = stderrBuffer.slice(start);
      if (stderrBuffer.length > STDERR_PENDING_CAP) {
        /* A newline-free flood: keep only the tail (the
         * app-error prefix check needs a line start; a partial
         * line this long is not one). */
        stderrBuffer = stderrBuffer.slice(-STDERR_PENDING_CAP);
      }
    });
    child.on('exit', () => {
      if (this._process !== child) return;
      this._running = false;
      const started = this._startedAt;
      this._failedFast = started !== null && (Date.now() - started) < 15 * 1000;
    });
  }

  // arman: core_process.dart:212-230 stop. Ends the core if this app
  // started it: asks it to exit, then closes its stdin, which ends it too.
  async stop(api) {
    /* Join an in-flight connect first so stop cannot race a
     * spawn and orphan the detached core. */
    if (this._connectFlight) { try { await this._connectFlight; } catch {} }
    const child = this._process;
    /* REPAIR 2091 (Medium 4): _running alone is not proof of
     * death (an 'error' event clears it) — a child with no exit
     * code/signal is treated as alive and stopped, never
     * silently orphaned behind a "stopped" answer. */
    const alive = () => !!child && child.exitCode == null && child.signalCode == null;
    if (child === null || (!this._running && !alive())) {
      /* REPAIR 2092 (lane B): an ADOPTED core (started by a
       * previous app instance — no child here) must still be
       * asked to exit, or stop reports success over a live
       * core holding the tunnel/proxy. 409 powered_off means
       * it is already off; unreachable means already gone.
       * Any other refusal is thrown, never swallowed. */
      const killAdoptedOrThrow = async (why) => {
        if (!this._killAdoptedCore) {
          throw new Error('Mozilla core ' + why + ' and no adopted-core ' +
            'kill seam is wired — cannot prove the core stopped');
        }
        /* REPAIR 2093 (L4) + 2094 (L2): the host seam proves
         * no exact-image-path core remains (enumeration
         * failure throws, death is re-verified); true = proven
         * clear. False or a throw = a resident core may
         * remain — fail honestly instead of reporting stopped. */
        const cleared = await withTimeout(
          Promise.resolve().then(() => this._killAdoptedCore(this.executable)), 3000);
        if (!cleared) {
          throw new Error('Mozilla core ' + why + ' and an adopted core ' +
            'at the exact image path could not be stopped — it may still be resident');
        }
      };
      if (api) {
        try {
          await withTimeout(api.exitCore(), 3000);
        } catch (e) {
          /* REPAIR 2093 (M3): the FIELD is the contract —
           * Go's 409 body is {"exiting":false,"powered_off":
           * true,"error":"the proxy is off, but …"} and the
           * message never contains the word powered_off, so
           * the old message regex never matched and stop
           * threw over a core that had powered off. */
          const poweredOff = e && e.statusCode === 409 &&
            (e.poweredOff === true || !!(e.body && e.body.powered_off === true));
          const gone = e && e.name === 'MozillaCoreUnavailable';
          /* REPAIR 2094 (rescan 2093 L2): a 401 is Go's
           * guard answering 'login required' when the local
           * token does not match (dashboard.go guard) — the
           * cachedApi-from-ensure-time shape after the core
           * rotated its token. Something IS resident and
           * answering; the old shape threw honestly but never
           * tried the kill seam, leaving the core up. Fall
           * back to the exact-image kill seam; only its
           * proven clear reports stopped. */
          const rotatedToken = e && e.statusCode === 401;
          if (rotatedToken) {
            await killAdoptedOrThrow('dashboard token was rejected (401, rotated token)');
          } else if (!poweredOff && !gone) throw e;
        }
      } else {
        await killAdoptedOrThrow('API/token unreadable');
      }
      if (this._process === child) this._process = null;
      this._running = false;
      return;
    }
    try {
      await withTimeout(api ? api.exitCore() : Promise.resolve(), 3000);
    } catch {
      // Closing stdin below stops it anyway.
    }
    try {
      await withTimeout(new Promise((resolve) => {
        try {
          child.stdin.end(() => resolve());
        } catch {
          resolve();
        }
      }), 1000);
    } catch {
      // Already gone.
    }
    // Give it a moment to restore the system proxy before the app exits.
    for (let i = 0; i < 30 && alive(); i += 1) {
      await sleep(100); // eslint-disable-line no-await-in-loop
    }
    if (alive()) {
      /* H14: still alive — kill it rather than orphaning a
       * detached core holding the tunnel/proxy. */
      try { child.kill(); } catch {}
      for (let i = 0; i < 20 && alive(); i += 1) {
        await sleep(100); // eslint-disable-line no-await-in-loop
      }
    }
    if (alive()) {
      /* REPAIR 2091 (Medium 4): escalate to SIGKILL and, if the
       * core STILL lives, keep ownership recorded and fail
       * loudly — never report stopped over a live detached
       * core (the old code cleared _process/_running here). */
      try { child.kill('SIGKILL'); } catch {}
      for (let i = 0; i < 20 && alive(); i += 1) {
        await sleep(100); // eslint-disable-line no-await-in-loop
      }
    }
    if (alive()) {
      this._running = true;
      throw new Error('Mozilla core (pid ' + child.pid + ') did not stop — it is still running');
    }
    if (this._process === child) this._process = null;
    this._running = false;
  }
}

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

function withTimeout(promise, ms) {
  return Promise.race([
    promise,
    new Promise((_, reject) => setTimeout(() => reject(new Error('timeout')), ms)),
  ]);
}

// ---------------------------------------------------------------------------
// TunService (arman: app/lib/core/tun_service.dart TunService)
// ---------------------------------------------------------------------------

class MozillaTunService {
  constructor(executable) {
    this.executable = executable;
  }

  // arman: tun_service.dart TunService.besideCore — the service is in the
  // same folder as the core. Binary name is Ember's rename (delta U-1).
  static besideCore(coreExecutable) {
    return new MozillaTunService(path.join(
      path.dirname(coreExecutable), MOZILLA_ARMAN.tunExeName));
  }

  install() { return this._run('install'); }
  uninstall() { return this._run('uninstall'); }

  // arman: tun_service.dart _run. Exit 0 done, 3 the prompt declined,
  // anything else failed with the reason on stderr (first line).
  _run(command) {
    return new Promise((resolve) => {
      if (!fs.existsSync(this.executable)) {
        resolve({ ok: false, kind: 'failed', error: `${this.executable} is missing` });
        return;
      }
      execFile(this.executable, [command], { windowsHide: true }, (err, _stdout, stderr) => {
        if (err && typeof err.code === 'number') {
          if (err.code === 3) {
            resolve({ ok: false, kind: 'cancelled' });
            return;
          }
          resolve({ ok: false, kind: 'failed', error: MozillaTunService._firstLine(stderr, `exit code ${err.code}`) });
          return;
        }
        if (err) {
          resolve({ ok: false, kind: 'failed', error: err.message || String(err) });
          return;
        }
        resolve({ ok: true, kind: 'done' });
      });
    });
  }

  static _firstLine(text, fallback) {
    const line = String(text || '').trim().split('\n')[0].trim();
    const stripped = line.replace(/^firefox-vpn-tun:\s*/, '');
    return stripped === '' ? fallback : stripped;
  }
}

module.exports = {
  MOZILLA_ARMAN,
  MOZILLA_CREDIT,
  ARMAN_HEAD_ONLY_NOT_IN_VENDORED_CORE,
  MozillaCoreUnavailable,
  MozillaCoreApiError,
  MozillaCoreLocator,
  MozillaCoreApi,
  MozillaCoreProcess,
  MozillaTunService,
  // Test seams (pure helpers, no I/O beyond the port bind in isFreePort).
  _internals: { portOf, withPort, isFreePort, findFreePort },
};
