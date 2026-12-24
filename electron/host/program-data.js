'use strict';
/* BUILD 2095 (scan 2026-12-24 M-3): ONE validator for the
 * ProgramData environment value, shared by every elevated
 * path (Lantern data dir, converge journal, host log,
 * uninstall cleanup). The app runs elevated and inherits the
 * user's environment; a poisoned per-user ProgramData value
 * must never redirect elevated writes/reads/deletes. Only
 * the real shape (<drive>:\ProgramData) is honoured on
 * win32; anything else falls back to C:\ProgramData.
 *
 * Test fixtures are explicit, never ambient: a fixture root
 * is honoured only when EMBER_PROGRAMDATA_FIXTURE=1 is set
 * beside it, and main.js deletes that flag from the
 * environment before loading host modules in a packaged
 * build, so a shipped app can never be fixture-redirected
 * by inherited env. On non-win32 dev/test hosts the env
 * value is honoured as-is (the shipped app is Windows-only;
 * a literal C:\ProgramData would be litter there). */
function validatedProgramData(env) {
  const e = env || process.env;
  const v = e && e.ProgramData;
  if (/^[A-Za-z]:\\ProgramData$/i.test(v || '')) return v;
  if (v && e.EMBER_PROGRAMDATA_FIXTURE === '1') return v;
  if (v && process.platform !== 'win32') return v;
  return 'C:\\ProgramData';
}
module.exports = { validatedProgramData };
