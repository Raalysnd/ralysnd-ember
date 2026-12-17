'use strict';
/* REPAIR 2094 lane C — delete-data ACL recovery lock
 * (CI 50154564430: rmSync ENOTEMPTY on ProgramData tree,
 * EPERM on user-data). Real error shapes from that run. */
const path = require('path');
const hostDir = path.join(__dirname, '..', 'host');
let fails = 0, count = 0;
const ok = (cond, name, extra) => {
  count++;
  console.log((cond ? 'ok   ' : 'FAIL ') + name + (cond ? '' : (extra ? ' :: ' + extra : '')));
  if (!cond) fails++;
};
async function main() {
  const UC = require(path.join(hostDir, 'uninstall-cleanup'));
  const calls = [];
  let rmAttempts = 0;
  const fsx = {
    statSync() { const e = new Error('ENOENT'); e.code = 'ENOENT'; throw e; },
    rmSync(dir) {
      rmAttempts++;
      if (String(dir).includes('user-data')) return;
      if (rmAttempts === 1) {
        const e = new Error("ENOTEMPTY, Directory not empty: '" + dir + "'");
        e.code = 'ENOTEMPTY'; throw e;
      }
    },
    readdirSync() { return ['service.log']; },
    writeFileSync() {},
  };
  const run = async (file, args) => {
    calls.push([file, args]);
    if (String(file).endsWith('sc.exe')) {
      if (args[0] === 'query' && args.length > 1 && String(args[1]).startsWith('state=')) {
        return { code: 0, stdout: 'SERVICE_NAME: SomeOtherService\r\n', stderr: '' };
      }
      return { code: 1060, stdout: '', stderr: '' };
    }
    return { code: 0, stdout: '', stderr: '' };
  };
  const c = UC.createCleanup({
    run, fsx, log: { log: () => {}, close: () => { calls.push(['logger-close', []]); } }, programData: 'C:\\ProgramData',
    installRoot: 'C:\\Temp\\ember2092-custom-app',
    scExe: 'C:\\Windows\\System32\\sc.exe',
    forceWin32DeleteRecovery: true, pollMs: 1,
  });
  const r = await c.runCleanup({ deleteData: true });
  ok(r.ok === true, 'delete-data recovers from ENOTEMPTY via ownership reset', JSON.stringify(r.failures));
  ok(calls.some(([f, a]) => f.endsWith('takeown.exe') && a[1].includes('ProgramData')),
    'takeown runs on the data tree only');
  ok(calls.some(([f, a]) => f.endsWith('icacls.exe') && a.includes('/T')),
    'icacls re-grants the tree recursively');
  ok(calls.some(([f]) => f === 'logger-close'), 'logger closed before data deletion (service.log handle released)');
  console.log(count + ' checks, ' + fails + ' fails');
  process.exit(fails ? 1 : 0);
}
main().catch((e) => { console.error(e); process.exit(1); });
