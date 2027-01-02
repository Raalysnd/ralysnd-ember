'use strict';
/* BUILD 2109 M-ENG1: one owned-PID registry for every core this
 * host spawns outside proc-manager (Mozilla driver core, V2Ray
 * ping/speed/validate throwaways). Same-image reap and converge
 * orphan-kill consult the UNION of proc-manager children and
 * this registry — before, a connect reap could kill a live
 * ping core and converge could kill the Mozilla core, because
 * neither was in proc-manager's states. In-memory only;
 * entries drop on child exit. Leaves behind: nothing. */
const owned = new Set();
function registerOwnedChild(child) {
  if (!child || typeof child.pid !== 'number' || child.pid <= 0) return;
  owned.add(child.pid);
  if (typeof child.once === 'function') child.once('exit', () => owned.delete(child.pid));
}
function ownedPids() { return new Set(owned); }
module.exports = { registerOwnedChild, ownedPids };
