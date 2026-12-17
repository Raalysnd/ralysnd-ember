'use strict';
/* BUILD 2050 (R-08) — reapExePath: the successor of the Go
 * service's same-image reap (core/cmd/ember-service/
 * reap_windows.go). Before a launch, kill every process whose
 * image is EXACTLY the exe being launched and which this host
 * did not start (a crashed earlier host left it holding the
 * engine's ports or identity). The host's own children and the
 * host itself are never touched. MLM's discipline is per-role
 * surgical kills; Ember keeps the blanket same-image reap
 * because 2049's ladder engines depend on it (DEV, R-08).
 *
 * Windows: Toolhelp32 snapshot + QueryFullProcessImageName via
 * koffi/kernel32 (the reap_windows.go shape). Linux (dev/test):
 * /proc scan with readlink'd image paths.
 * REPAIR 2094 (rescan 2093 L2): an enumeration FAILURE
 * (koffi/snapshot/Process32First, /proc unreadable) THROWS —
 * the old empty-snapshot shape let killAdoptedCore report
 * 'clear' over a resident core it never saw. Nothing is
 * killed on a guess (reapExePath still catches and kills
 * nothing), but 'none found' is now a proven empty. A
 * process whose image cannot be read stays IN the list
 * with image:null and its snapshot basename (exeName), so
 * a same-basename suspect is named, never invisible. */
const fs = require('fs');
const { canonical } = require('./core-paths');
const { namedStruct } = require('./koffi-types');

function createReaper(opts) {
  opts = opts || {};
  const platform = opts.platform || process.platform;
  const log = opts.log || (() => {});
  if (opts.processImages && opts.killPID) {   // test seam
    return makeReaper(opts.processImages, opts.killPID, opts.selfPid || process.pid);
  }
  if (platform === 'win32') {
    const w = win32Images(opts, log);
    return makeReaper(w.images, w.kill, process.pid);
  }
  if (platform === 'linux') {
    return makeReaper(linuxImages, linuxKill, process.pid);
  }
  return makeReaper(() => new Map(), () => {}, process.pid);
}

function makeReaper(processImages, killPID, selfPid) {
  return {
    /* reapExePath(exe, owned:Set<int>) — synchronous, best-effort. */
    reapExePath(exe, owned) {
      const want = canonical(String(exe || ''));
      if (!want) return;
      let images;
      try { images = processImages(); } catch { return; }
      for (const [pid, image] of images) {
        if (pid === selfPid || (owned && owned.has(pid))) continue;
        if (canonical(String(image)) === want) {
          /* PID-reuse guard: killPID re-verifies the image
           * at kill time when it can (win32/linux seams). */
          try { killPID(pid, image); } catch {}
        }
      }
    },
  };
}

/* ---------------- Linux: /proc ---------------- */
function linuxList() {
  let dirs;
  try { dirs = fs.readdirSync('/proc'); }
  catch (e) { throw new Error('process enumeration failed: cannot read /proc (' +
    String((e && e.message) || e) + ')'); }
  const out = [];
  for (const d of dirs) {
    if (!/^\d+$/.test(d)) continue;
    const pid = Number(d);
    try {
      const image = fs.readlinkSync('/proc/' + d + '/exe').replace(/ \(deleted\)$/, '');
      out.push({ pid, image, exeName: image.split('/').pop() });
    } catch {
      /* Exited mid-scan, or not ours to see: keep the row
       * with the comm basename when it can be read, so a
       * same-basename suspect is visible (L2). A pid whose
       * comm is also gone exited mid-scan — no row. */
      try {
        const exeName = fs.readFileSync('/proc/' + d + '/comm', 'utf8').trim();
        if (exeName) out.push({ pid, image: null, exeName });
      } catch { /* exited mid-scan */ }
    }
  }
  return out;
}
function linuxImages() {
  const out = new Map();
  for (const r of linuxList()) if (r.image) out.set(r.pid, r.image);
  return out;
}
function linuxKill(pid, expectedImage) {
  try {
    if (expectedImage) {
      const now = fs.readlinkSync('/proc/' + pid + '/exe').replace(/ \(deleted\)$/, '');
      if (canonical(now) !== canonical(String(expectedImage))) return false;
    }
    process.kill(pid, 'SIGKILL');
    return true;
  } catch { return false; }
}

/* ---------------- Windows: Toolhelp32 via koffi ---------------- */
const TH32CS_SNAPPROCESS = 0x00000002;
const PROCESS_TERMINATE_W = 0x00000001;
const PROCESS_QUERY_LIMITED_INFORMATION = 0x00001000;

function win32Images(opts, log) {
  let lib = null, loadError = null;
  function load() {
    if (lib || loadError) return lib;
    try {
      const koffi = opts.koffi || require('koffi');
      const k32 = koffi.load('kernel32.dll');
      /* FIX ROUND 3b: register through namedStruct — the
       * named-type registry is process-global, and main.js
       * builds a reaper AND a process seam (which builds a
       * second win32Images internally), so a per-instance
       * koffi.struct('PROCESSENTRY32W') threw "Duplicate type
       * name" on the second instance's load. */
      const ENTRY = namedStruct(koffi, 'PROCESSENTRY32W', {
        dwSize: 'uint32', cntUsage: 'uint32', th32ProcessID: 'uint32',
        th32DefaultHeapID: 'uintptr', th32ModuleID: 'uint32',
        cntThreads: 'uint32', th32ParentProcessID: 'uint32',
        pcPriClassBase: 'int32', dwFlags: 'uint32',
        szExeFile: koffi.array('char16', 260),
      });
      lib = { koffi, ENTRY,
        CreateToolhelp32Snapshot: k32.func('void* __stdcall CreateToolhelp32Snapshot(uint32 dwFlags, uint32 th32ProcessID)'),
        Process32FirstW: k32.func('bool __stdcall Process32FirstW(void *hSnapshot, _Inout_ PROCESSENTRY32W *lppe)'),
        Process32NextW: k32.func('bool __stdcall Process32NextW(void *hSnapshot, _Inout_ PROCESSENTRY32W *lppe)'),
        /* bInheritHandle is a Windows BOOL (4-byte int), not
         * koffi's 1-byte C99 bool — int32 (FIX ROUND 3). */
        OpenProcess: k32.func('void* __stdcall OpenProcess(uint32 dwDesiredAccess, int32 bInheritHandle, uint32 dwProcessId)'),
        QueryFullProcessImageNameW: k32.func('bool __stdcall QueryFullProcessImageNameW(void *hProcess, uint32 dwFlags, _Out_ char16 *lpExeName, _Inout_ uint32 *lpdwSize)'),
        TerminateProcess: k32.func('bool __stdcall TerminateProcess(void *hProcess, uint32 uExitCode)'),
        CloseHandle: k32.func('bool __stdcall CloseHandle(void *hObject)'),
      };
    } catch (e) { loadError = e; }
    return lib;
  }
  /* REPAIR 2091 (Medium 3): the image buffer was 130 chars —
   * any engine installed under a path longer than that was
   * invisible to reap/converge (and unverifiable at kill time).
   * Start at 1024 chars and grow once to the size Windows
   * reports, capped at the 32768-char long-path limit. */
  function queryImage(L, h) {
    let chars = 1024;
    for (let attempt = 0; attempt < 2; attempt++) {
      const nameBuf = Buffer.alloc(chars * 2);
      const size = [chars];
      if (L.QueryFullProcessImageNameW(h, 0, nameBuf, size)) {
        return nameBuf.subarray(0, size[0] * 2).toString('utf16le');
      }
      if (!(size[0] > chars) || size[0] > 32768) return null;
      chars = size[0];
    }
    return null;
  }
  /* REPAIR 2094 (L2): list() is the honest enumeration —
   * it THROWS when the snapshot cannot be taken at all
   * (koffi load failure, INVALID_HANDLE_VALUE, Process32First
   * failure) instead of returning an empty map a caller
   * could read as 'no core resident'. Rows whose image
   * cannot be read (OpenProcess or QueryFullProcessImageName
   * refused — protected/elevated processes) stay in the
   * list as { pid, image: null, exeName: szExeFile } so a
   * same-basename suspect is named by the caller. */
  function list() {
    const L = load();
    if (!L) {
      const why = String((loadError && loadError.message) || loadError || 'koffi unavailable');
      log('ember-service: reap snapshot FAILED: ' + why);
      throw new Error('process enumeration failed: ' + why);
    }
    const snap = L.CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
    if (!snap || snap === -1 || snap === -1n) {
      throw new Error('process enumeration failed: CreateToolhelp32Snapshot returned no snapshot');
    }
    const out = [];
    try {
      const entry = { dwSize: L.koffi.sizeof(L.ENTRY) };
      /* FIX ROUND 3: koffi.alloc(type, length) takes a NUMERIC
       * element count and returns a raw pointer — passing the
       * entry OBJECT as the length threw "Unexpected Object
       * value for length, expected number" on first Windows
       * execution. Allocate one element, then encode into it
       * (the documented koffi 3.3.8 idiom). */
      const buf = L.koffi.alloc(L.ENTRY, 1);
      L.koffi.encode(buf, L.ENTRY, entry);
      if (!L.Process32FirstW(snap, buf)) {
        throw new Error('process enumeration failed: Process32FirstW returned no first process');
      }
      for (;;) {
        const e = L.koffi.decode(buf, L.ENTRY);
        const exeName = typeof e.szExeFile === 'string'
          ? e.szExeFile.split('\0')[0] : null;
        let image = null;
        const h = L.OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, 0 /* BOOL FALSE */, e.th32ProcessID);
        if (h) {
          try { image = queryImage(L, h); }
          finally { try { L.CloseHandle(h); } catch {} }
        }
        out.push({ pid: e.th32ProcessID, image: image || null,
          exeName: exeName || (image ? image.split(/[\\/]/).pop() : null) });
        if (!L.Process32NextW(snap, buf)) break;
      }
    } finally { try { L.CloseHandle(snap); } catch {} }
    return out;
  }
  function images() {
    const out = new Map();
    for (const r of list()) if (r.image) out.set(r.pid, r.image);
    return out;
  }
  function kill(pid, expectedImage) {
    const L = load();
    if (!L) return false;
    const h = L.OpenProcess(PROCESS_TERMINATE_W | PROCESS_QUERY_LIMITED_INFORMATION, 0 /* BOOL FALSE */, pid);
    if (!h) return false;
    try {
      /* PID-reuse guard: re-verify the image on the OPEN
       * handle immediately before terminating. */
      if (expectedImage) {
        const image = queryImage(L, h);
        if (!image) return false;
        if (canonical(image) !== canonical(String(expectedImage))) return false;
      }
      return !!L.TerminateProcess(h, 1);
    } finally { try { L.CloseHandle(h); } catch {} }
  }
  return { images, list, kill };
}

/* ---------------- BUILD 2050 WS-F: the converge step-3 seam (R-40) ----------------
 * createProcessSeam(opts) — the REAL process seam converge-on-start
 * step 3 was missing (WS-E named the gap: reap exported only
 * reapExePath, so step 3 was skip-and-log). It provides exactly
 * the three operations converge's _stepOrphans consumes:
 *   listProcesses()       → [{pid, image}] — every process the OS
 *                           will show us, image = full path where
 *                           the OS gives one (Toolhelp32 +
 *                           QueryFullProcessImageNameW on win32,
 *                           /proc/<pid>/exe on Linux);
 *   enableDebugPrivilege()→ bool — SeDebugPrivilege enabled on
 *                           THIS process's token BEFORE any kill
 *                           attempt (win32: OpenProcessToken +
 *                           LookupPrivilegeValueW('SeDebugPrivilege')
 *                           + AdjustTokenPrivileges, honouring
 *                           ERROR_NOT_ALL_ASSIGNED; Linux: there is
 *                           no token privilege to enable — true
 *                           only when already root, else false,
 *                           honestly);
 *   killProcess(pid)      → bool — TerminateProcess on win32,
 *                           SIGKILL on Linux; false when the OS
 *                           refuses (an unkillable orphan is
 *                           converge's occupied evidence).
 * Test seams: opts.listProcesses / opts.enableDebugPrivilege /
 * opts.killProcess / opts.processImages+opts.killPID override the
 * platform legs, exactly as createReaper's seam does. */
function createProcessSeam(opts) {
  opts = opts || {};
  const platform = opts.platform || process.platform;
  const log = opts.log || (() => {});
  const reaper = createReaper(opts);
  if (opts.listProcesses && opts.enableDebugPrivilege && opts.killProcess) {
    return { reapExePath: reaper.reapExePath,
      listProcesses: opts.listProcesses,
      enableDebugPrivilege: opts.enableDebugPrivilege,
      killProcess: opts.killProcess };
  }
  if (platform === 'win32') {
    const w = win32Images(opts, log);
    return { reapExePath: reaper.reapExePath,
      /* Throws on enumeration failure (L2) — callers must
       * never read a failed snapshot as 'nothing resident'. */
      listProcesses: async () => w.list(),
      enableDebugPrivilege: async () => win32EnableDebugPrivilege(opts),
      killProcess: async (pid, image) => { try { return !!w.kill(pid, image); } catch { return false; } } };
  }
  if (platform === 'linux') {
    return { reapExePath: reaper.reapExePath,
      listProcesses: async () => linuxList(),
      enableDebugPrivilege: async () => (typeof process.getuid === 'function' ? process.getuid() === 0 : false),
      killProcess: async (pid, image) => linuxKill(pid, image) };
  }
  return { reapExePath: reaper.reapExePath,
    /* Unsupported platform: enumeration is UNAVAILABLE, not
     * empty — throw so no caller proves 'clear' from it. */
    listProcesses: async () => {
      throw new Error('process enumeration unavailable on platform ' + platform);
    },
    enableDebugPrivilege: async () => false,
    killProcess: async () => false };
}

/* win32EnableDebugPrivilege — enable SeDebugPrivilege on the
 * current process token (advapi32 via koffi). Returns true only
 * when AdjustTokenPrivileges succeeded AND GetLastError is not
 * ERROR_NOT_ALL_ASSIGNED (1300) — the privilege must actually be
 * held, not merely requested. Fails soft to false when FFI is
 * unavailable (converge then still attempts the kill and records
 * the outcome honestly). */
function win32EnableDebugPrivilege(opts) {
  try {
    const koffi = (opts && opts.koffi) || require('koffi');
    const adv = koffi.load('advapi32.dll');
    const k32 = koffi.load('kernel32.dll');
    /* FIX ROUND 3: TokenHandle is _Out_ — without the qualifier
     * koffi never copies the handle back, tokOut[0] stayed null
     * and AdjustTokenPrivileges ran on a NULL token (the
     * privilege could never be enabled on Windows).
     * DisableAllPrivileges is a Windows BOOL — int32, not
     * koffi's 1-byte bool. */
    const OpenProcessToken = adv.func('bool __stdcall OpenProcessToken(void *ProcessHandle, uint32 DesiredAccess, _Out_ void **TokenHandle)');
    const LookupPrivilegeValue = adv.func('bool __stdcall LookupPrivilegeValueW(const char16 *lpSystemName, const char16 *lpName, void *lpLuid)');
    const AdjustTokenPrivileges = adv.func('bool __stdcall AdjustTokenPrivileges(void *TokenHandle, int32 DisableAllPrivileges, void *NewState, uint32 BufferLength, void *PreviousState, uint32 *ReturnLength)');
    const GetCurrentProcess = k32.func('void* __stdcall GetCurrentProcess()');
    const CloseHandle = k32.func('bool __stdcall CloseHandle(void *hObject)');
    const GetLastError = k32.func('uint32 __stdcall GetLastError()');
    const tokOut = [null];
    // TOKEN_ADJUST_PRIVILEGES (0x20) | TOKEN_QUERY (0x08)
    if (!OpenProcessToken(GetCurrentProcess(), 0x0020 | 0x0008, tokOut)) return false;
    const token = tokOut[0];
    try {
      const luid = Buffer.alloc(8);
      if (!LookupPrivilegeValue(null, 'SeDebugPrivilege', luid)) return false;
      const privs = Buffer.alloc(16);
      privs.writeUInt32LE(1, 0);
      luid.copy(privs, 4);
      privs.writeUInt32LE(0x00000002 /* SE_PRIVILEGE_ENABLED */, 12);
      if (!AdjustTokenPrivileges(token, 0 /* BOOL FALSE */, privs, 0, null, null)) return false;
      if (GetLastError() === 1300 /* ERROR_NOT_ALL_ASSIGNED */) return false;
      return true;
    } finally { try { CloseHandle(token); } catch {} }
  } catch { return false; }
}

/* createKillAdoptedCore({ listProcesses, killProcess,
 * enableDebugPrivilege?, log?, sleep?, verifyTimeoutMs?,
 * selfPid? }) → async (executable) => bool.
 * REPAIR 2093 (L4) + REPAIR 2094 (rescan 2093 L2): stop an
 * adopted Mozilla core whose API/token cannot be used.
 * True ONLY when death/absence is PROVEN:
 *   - SeDebugPrivilege is enabled BEFORE the first
 *     enumeration (visibility first, not after);
 *   - an enumeration failure THROWS out of listProcesses
 *     and propagates — never an empty-list 'clear';
 *   - exact-image-path matches are killed (PID-reuse
 *     re-verified inside killProcess) and death is verified
 *     by bounded re-enumeration — TerminateProcess alone
 *     is not death;
 *   - a same-basename process whose image cannot be read
 *     is a suspect: a kill attempt is made with the exact
 *     expected image (killProcess re-verifies on the open
 *     handle, so a foreign same-basename process is never
 *     terminated), and the suspect must then be gone or
 *     readable-as-foreign, else false;
 *   - invisible processes with a DIFFERENT basename cannot
 *     be the core and do not block a proven clear.
 * False (or a throw) = a resident core may remain; the
 * driver fails the stop honestly. Leaves behind: nothing
 * new — the same exact-image reap converge uses. */
function createKillAdoptedCore(opts) {
  const o = opts || {};
  const log = typeof o.log === 'function' ? o.log : () => {};
  const sleep = typeof o.sleep === 'function'
    ? o.sleep : (ms) => new Promise((r) => setTimeout(r, ms));
  const verifyTimeoutMs = o.verifyTimeoutMs != null ? o.verifyTimeoutMs : 2000;
  const selfPid = o.selfPid || process.pid;
  return async function killAdoptedCore(executable) {
    const want = canonical(String(executable || ''));
    if (!want) return false;
    const wantName = want.split('/').pop();
    if (typeof o.enableDebugPrivilege === 'function') {
      try { await o.enableDebugPrivilege(); } catch { /* kill may still work */ }
    }
    const classify = (list) => {
      const rows = list instanceof Map
        ? [...list.entries()].map(([pid, image]) => ({ pid, image }))
        : (list || []);
      const live = rows.filter((r) => r && r.pid !== selfPid);
      return {
        matches: live.filter((r) => r.image && canonical(String(r.image)) === want),
        /* Linux comm truncates to 15 chars
         * ('firefox-vpn-cor') — a truncated prefix is
         * still a suspect, never a proven clear. */
        suspects: live.filter((r) => {
          if (r.image || !r.exeName) return false;
          const name = String(r.exeName).toLowerCase();
          return name === wantName ||
            (name.length >= 15 && wantName.startsWith(name));
        }),
      };
    };
    /* Throws on enumeration failure — propagates honestly. */
    let { matches, suspects } = classify(await o.listProcesses());
    if (!matches.length && !suspects.length) return true;
    try {
      log('ember-host: mozilla stop: API/token unusable — stopping ' +
        matches.length + ' adopted core process(es) at the exact image path' +
        (matches.length ? ' (pid ' + matches.map((m) => m.pid).join(', ') + ')' : '') +
        (suspects.length
          ? '; ' + suspects.length + ' same-basename process(es) with unreadable image (pid ' +
            suspects.map((m) => m.pid).join(', ') + ')'
          : ''));
    } catch {}
    for (const m of matches) {
      try { await o.killProcess(m.pid, m.image); } catch { /* verify decides */ }
    }
    for (const m of suspects) {
      /* Expected-image kill: reap re-verifies the image on
       * the open handle before TerminateProcess, so this
       * terminates ONLY if it truly is the exact core. */
      try { await o.killProcess(m.pid, executable); } catch { /* verify decides */ }
    }
    const deadline = Date.now() + verifyTimeoutMs;
    for (;;) {
      let now;
      try { now = classify(await o.listProcesses()); }
      catch (e) {
        try {
          log('ember-host: mozilla stop: death verification enumeration FAILED (' +
            String((e && e.message) || e) + ') — cannot prove the adopted core stopped');
        } catch {}
        return false;
      }
      if (!now.matches.length && !now.suspects.length) return true;
      matches = now.matches; suspects = now.suspects;
      if (Date.now() >= deadline) {
        try {
          log('ember-host: mozilla stop: adopted core still resident after termination ' +
            '(exact pid ' + matches.map((m) => m.pid).join(', ') +
            (suspects.length ? '; unreadable same-basename pid ' +
              suspects.map((m) => m.pid).join(', ') : '') + ')');
        } catch {}
        return false;
      }
      /* Re-attempt while waiting: a suspect that became
       * readable-as-exact, or a match that survived the
       * first TerminateProcess, gets another exact-image
       * attempt; a foreign suspect is re-verified and
       * never terminated by the seam. */
      for (const m of matches) {
        try { await o.killProcess(m.pid, m.image); } catch { /* verify decides */ }
      }
      for (const m of suspects) {
        try { await o.killProcess(m.pid, executable); } catch { /* verify decides */ }
      }
      await sleep(100);
    }
  };
}

module.exports = { createReaper, createProcessSeam, win32EnableDebugPrivilege,
  createKillAdoptedCore };
