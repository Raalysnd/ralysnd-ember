'use strict';
/* AUDIT 2094 lane C — privacy/security fixes M6-M9, M12, L6, L8.
 * JS side: M7 shell.log scrub, M8 disk-scrub normalization +
 * destination/identity/profile labels, M9 user-data ACL pin
 * (source shape; the DACL itself is Windows-only), M12 quit
 * settle ordering (Mozilla core before TUN/disarm/restore).
 * Go side (M6 caches, M8 scrub.go mirror) is pinned by the
 * Go tests beside those packages — CI runs them. */
const fs = require('fs');
const path = require('path');
const hostDir = path.join(__dirname, '..', 'host');
let fails = 0, count = 0;
const ok = (cond, name, extra) => {
  count++;
  console.log((cond ? 'ok   ' : 'FAIL ') + name + (cond ? '' : (extra ? ' :: ' + extra : '')));
  if (!cond) fails++;
};

async function main() {
  const { scrubChildLineForDisk, scrubShellLine } = require(path.join(hostDir, 'host-log'));

  /* ---- M8: obfuscated credential labels fold, then redact ---- */
  const secret = 'hunter2x';
  for (const [name, line] of [
    ['homoglyph', 'pаssword=' + secret],
    ['fullwidth', 'ｐａｓｓｗｏｒｄ=' + secret],
    ['accented', 'pässword=' + secret],
    ['zero-width inside label', 'pass\u200bword=' + secret],
    ['zero-width split label', 'tok\u200ben ' + secret],
    ['zero-width before separator', 'password\u200b=' + secret],
    ['zero-width inside value', 'password=hunt\u200ber2x'],
    ['ANSI in label', 'pass\u001b[0mword=' + secret],
    ['bidi control in label', 'pass\u202eword=' + secret],
  ]) {
    const out = scrubChildLineForDisk(line);
    ok(!out.includes(secret) && !out.includes('hunt'),
      'M8 disk scrub hides ' + name, out);
  }

  /* ---- M8: single-label destinations + identity + encoded IPs ---- */
  for (const [line, leak] of [
    ['server myserver', 'myserver'],
    ['host: myserver', 'myserver'],
    ['sni=myserver', 'myserver'],
    ['server=myserver', 'myserver'],
    ['exit\u200bmyserver', 'myserver'],
    ['dial münchen-server', 'münchen'],
    ['host: münchen', 'münchen'],
    ['dial 2130706433', '2130706433'],
    ['dial 017700000001', '017700000001'],
    ['server 2130706433:443', '2130706433'],
    ['connect 0x7f.0.0.1', '0x7f'],
    ['dial 0x7f000001', '0x7f000001'],
    ['user: alice', 'alice'],
    ['username=alice', 'alice'],
    ['user=alice', 'alice'],
    ['login: alice', 'alice'],
    ['uid=12345', '12345'],
    ['profile=Germany Frankfurt 01 protocol=vless', 'Frankfurt'],
    ['subscription=My Provider DE', 'Provider'],
  ]) {
    const out = scrubChildLineForDisk(line);
    ok(!out.includes(leak), 'M8 disk scrub hides: ' + line, out);
  }

  /* ---- M8: diagnostic prose survives byte-identical ---- */
  for (const line of [
    'token expires', 'exit code 0', 'server ready',
    'host is missing', 'user is missing', 'username is required',
    'server unreachable', 'account joined', 'server 443',
    'short line', 'wait\u2026 done',
  ]) {
    ok(scrubChildLineForDisk(line) === line,
      'M8 disk scrub keeps prose: ' + line, scrubChildLineForDisk(line));
  }

  /* ---- M7: shell lines scrubbed before disk ---- */
  const shellOut = scrubShellLine(
    'shell toggleConnect engine=v2ray state=Idle running=false ' +
    'profile=DE Frankfurt secret-host');
  ok(!shellOut.includes('Frankfurt') && !shellOut.includes('secret-host'),
    'M7 shell profile name never reaches disk', shellOut);
  const shellErr = scrubShellLine('shell killswitch ARM FAILED error=dial myserver password=' + secret);
  ok(!shellErr.includes('myserver') && !shellErr.includes(secret),
    'M7 shell free-form error scrubbed', shellErr);
  const hostLogSrc = fs.readFileSync(path.join(hostDir, 'host-log.js'), 'utf8');
  ok(/shell\(line\) \{ this\.write\('ember-service: shell: ' \+ scrubShellLine\(line\)\); \}/
    .test(hostLogSrc), 'M7 HostLog.shell writes the scrubbed form');

  /* ---- M12: quit settle order, async ---- */
  const { QuitSettle } = require(path.join(hostDir, 'quit-settle'));
  {
    const order = [];
    const qs = new QuitSettle({
      log: { log: () => {} },
      ping: { cancel: async () => order.push('ping') },
      lantern: { settleForQuit: async () => { order.push('lantern'); return { stopped: true }; } },
      proc: { stopAll: async () => order.push('proc') },
      mozilla: { stop: async () => order.push('mozilla') },
      tun: { serviceStop: async () => order.push('tun') },
      killswitch: { disarm: async () => { order.push('disarm'); return { armed: false }; } },
      sysproxy: { restore: async () => { order.push('sysproxy'); return { ours: false }; } },
    });
    const r = await qs.settleForQuit();
    ok(JSON.stringify(order) ===
      JSON.stringify(['ping', 'lantern', 'proc', 'mozilla', 'tun', 'disarm', 'sysproxy']),
      'M12 async settle: Mozilla before TUN/disarm/restore', order.join(','));
    ok(r.mozillaStopped === true && r.tunServiceStopped === true &&
      r.killSwitchDisarmed === true && r.sysproxyRestored === true,
      'M12 settle result reports each step', JSON.stringify(r));
  }
  /* M12: a failed Mozilla stop still settles the rest, in order. */
  {
    const order = [];
    const qs = new QuitSettle({
      log: { log: () => {} },
      mozilla: { stop: async () => { order.push('mozilla'); throw new Error('held'); } },
      tun: { serviceStop: async () => order.push('tun') },
      killswitch: { disarm: async () => { order.push('disarm'); return { armed: false }; } },
      sysproxy: { restore: async () => { order.push('sysproxy'); return { ours: false }; } },
    });
    const r = await qs.settleForQuit();
    ok(JSON.stringify(order) === JSON.stringify(['mozilla', 'tun', 'disarm', 'sysproxy']) &&
      r.mozillaStopped === false,
      'M12 failed Mozilla stop: rest still settles, result honest', order.join(','));
  }
  /* ---- M12: quit settle order, sync (session-end/deadline) ---- */
  {
    const order = [];
    const qs = new QuitSettle({
      log: { log: () => {} },
      ping: { cancelSync: () => order.push('ping') },
      proc: { killAllSync: () => order.push('proc') },
      mozilla: { stopSync: () => order.push('mozilla') },
      tun: { serviceStopSync: () => order.push('tun') },
      killswitch: { disarmSync: () => order.push('disarm') },
      sysproxy: { restoreSync: () => order.push('sysproxy') },
    });
    qs.syncSettle();
    ok(JSON.stringify(order) ===
      JSON.stringify(['ping', 'proc', 'mozilla', 'tun', 'disarm', 'sysproxy']),
      'M12 sync settle: Mozilla before TUN/disarm/restore', order.join(','));
  }

  /* ---- M9 + M12 + L8: main.js wiring shapes ---- */
  const mainSrc = fs.readFileSync(path.join(__dirname, '..', 'main.js'), 'utf8');
  ok(mainSrc.includes('function pinUserDataAcl(dir)') &&
    mainSrc.includes("'D:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;OICI;FA;;;' + userSid + ')'") &&
    mainSrc.includes("pinUserDataAcl(path.join(appRoot(), 'user-data'))"),
    'M9 user-data protected DACL pinned at packaged launch');
  ok(mainSrc.includes('mozilla: { stop: () => mozillaStopDriverCore()') &&
    mainSrc.includes('settleResult.mozillaStopped'),
    'M12 main wires Mozilla into the settle; post-settle stop is backstop');
  ok(mainSrc.includes('legacyPin: !String(all[APP_LOCK_PIN_KEY]).startsWith(\'v2:\')') &&
    mainSrc.includes('legacyPin: !!a.legacyPin'),
    'L8 legacy PIN hash named in app-lock status');

  console.log('--- audit2094-laneC-privacy: ' + count + ' checks, ' + fails + ' failures');
  if (fails) process.exitCode = 1;
}
main().catch((e) => { console.error(e); process.exitCode = 1; });
