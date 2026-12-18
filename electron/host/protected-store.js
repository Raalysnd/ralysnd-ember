'use strict';
/* BUILD 2050 — protected-store: the protected-DACL discipline
 * the retired Go service applied to its ProgramData stores and
 * temp secrets, ported for the host managers:
 *
 *   - files: a protected DACL (inheritance cut) granting full
 *     control to SYSTEM + BUILTIN\Administrators only;
 *   - directories: the same, with object+container inherit so
 *     files created inside carry it.
 *
 * Windows mechanism: FFI via koffi to advapi32 —
 * ConvertStringSecurityDescriptorToSecurityDescriptorW turns
 * the SDDL form of exactly those DACLs into a descriptor and
 * SetNamedSecurityInfoW pins it with PROTECTED_DACL. No helper
 * binary. Off Windows (dev/test hosts — the shipped app is
 * Windows-only) the fallback is the POSIX shape the Go code
 * relied on there: mode 0600 files / 0700 dirs.
 *
 * verifyProtected(path, kind) reads the protection back: on
 * Windows the SE_DACL_PROTECTED control bit via
 * GetNamedSecurityInfoW + GetSecurityDescriptorControl; off
 * Windows the mode bits. It returns { known, protected } —
 * known=false means the platform could not answer, and callers
 * must not claim a verification they did not get. */
const fs = require('fs');

/* REPAIR 2094 final5 L-1: parse a DACL SDDL string
 * ("D:P(A;OICI;FA;;;SY)(A;;FR;;;BU)...") into its ACEs so a
 * pin can be VERIFIED by trustee list, not only by the
 * protected bit — an explicit ACE granting another local
 * account survived a D:P root pin on pre-existing children
 * and the old read-back could not see it. Pure. */
function parseDaclSddl(sddl) {
  const text = String(sddl || '');
  const daclAt = text.indexOf('D:');
  if (daclAt < 0) return null;
  const rest = text.slice(daclAt + 2);
  const flagsMatch = /^([A-Z]*)/.exec(rest);
  const flags = flagsMatch ? flagsMatch[1] : '';
  const aces = [];
  const aceRe = /\(([^()]*)\)/g;
  let m;
  while ((m = aceRe.exec(rest)) !== null) {
    const parts = m[1].split(';');
    if (parts.length < 6) continue;
    aces.push({ type: parts[0], flags: parts[1], rights: parts[2],
      trustee: parts[5] });
  }
  return { protected: flags.includes('P'), flags, aces };
}
/* Trustees allowed on Ember's user-data tree: SYSTEM,
 * BUILTIN\Administrators, and the owner's own SID. An
 * inherited ACE (ID flag) from the pinned root carries
 * exactly these; anything else explicit or inherited is
 * unauthorized. Deny ACEs for others do not grant access
 * and are not flagged. */
function daclUnauthorizedAces(parsed, userSid) {
  if (!parsed) return null;
  const allowed = new Set(['SY', 'BA', String(userSid || '')]);
  return parsed.aces.filter(a =>
    (a.type === 'A' || a.type === 'OA') && !allowed.has(a.trustee));
}

const SDDL_FILE = 'D:P(A;;FA;;;SY)(A;;FA;;;BA)';
const SDDL_DIR = 'D:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)';
const SE_DACL_PROTECTED = 0x1000;
const DACL_SECURITY_INFORMATION = 0x00000004;
const PROTECTED_DACL_SECURITY_INFORMATION = 0x80000000;

/* createProtector(opts) — opts: { platform, koffi } injectable
 * for tests. Returns { secureFile, secureDir, applySddl,
 * verifyProtected, available, detail }. secure* return null on success or an
 * Error (callers fail closed, exactly as the Go staging did). */
function createProtector(opts) {
  opts = opts || {};
  const platform = opts.platform || process.platform;
  if (platform !== 'win32') {
    return {
      platform, available: true, mechanism: 'posix-mode',
      secureFile(p) { try { fs.chmodSync(p, 0o600); return null; } catch (e) { return e; } },
      secureDir(p) { try { fs.chmodSync(p, 0o700); return null; } catch (e) { return e; } },
      /* BUILD 2055 (WS4): applySddl is the Windows-DACL-only
       * shared export (host-log's log tightening); off Windows
       * there is no DACL to pin, so it is a safe no-op — the
       * POSIX discipline above remains secureFile/secureDir's. */
      applySddl(p, sddl) { return null; },
      verifyProtected(p, kind) {
        try {
          const mode = fs.statSync(p).mode;
          return { known: true, protected: (mode & 0o077) === 0 };
        } catch { return { known: false, protected: false }; }
      },
      readDacl() { return { known: false, sddl: null, parsed: null }; },
    };
  }
  let lib = null, loadError = null;
  function load() {
    if (lib || loadError) return lib;
    try {
      const koffi = opts.koffi || require('koffi');
      const adv = koffi.load('advapi32.dll');
      lib = {
        koffi,
        /* FIX ROUND 3 (Defect B): every out-parameter below is
         * declared _Out_. Without the qualifier koffi 3.3.8
         * treats a pointer argument as INPUT-ONLY: the native
         * call writes into a koffi-owned transient cell and the
         * value is never copied back into the caller's [x]
         * array (proven against the installed koffi). The old
         * prototypes therefore never returned the converted
         * descriptor — `sd` stayed null and the chain called
         * GetSecurityDescriptorDacl on a NULL descriptor,
         * killing the process natively (CI run 4, harness2050
         * §B). The LPBOOL parameters of GetSecurityDescriptorDacl
         * are int32, not koffi `bool`: Windows BOOL is 4 bytes,
         * koffi bool is 1 byte, and the native 4-byte write
         * through a 1-byte cell is a heap overflow.
         * pObjectName stays `char16 *` (MSDN's LPWSTR is
         * non-const) — a JS string is koffi's input-string
         * path and is sound there. */
        ConvertSD: adv.func('bool __stdcall ConvertStringSecurityDescriptorToSecurityDescriptorW(const char16 *StringSecurityDescriptor, uint32 StringSDRevision, _Out_ void **SecurityDescriptor, _Out_ uint32 *SecurityDescriptorSize)'),
        SetNamed: adv.func('uint32 __stdcall SetNamedSecurityInfoW(char16 *pObjectName, int ObjectType, uint32 SecurityInfo, void *psidOwner, void *psidGroup, void *pDacl, void *pSacl)'),
        GetNamed: adv.func('uint32 __stdcall GetNamedSecurityInfoW(char16 *pObjectName, int ObjectType, uint32 SecurityInfo, _Out_ void **ppsidOwner, _Out_ void **ppsidGroup, _Out_ void **ppDacl, _Out_ void **ppSacl, _Out_ void **ppSecurityDescriptor)'),
        GetControl: adv.func('bool __stdcall GetSecurityDescriptorControl(void *pSecurityDescriptor, _Out_ uint16 *pControl, _Out_ uint32 *lpdwRevision)'),
        GetDacl: adv.func('bool __stdcall GetSecurityDescriptorDacl(void *pSecurityDescriptor, _Out_ int32 *lpbDaclPresent, _Out_ void **pDacl, _Out_ int32 *lpbDaclDefaulted)'),
        ConvertToString: adv.func('bool __stdcall ConvertSecurityDescriptorToStringSecurityDescriptorW(void *SecurityDescriptor, uint32 RequestedStringSDRevision, uint32 SecurityInformation, _Out_ void **StringSecurityDescriptor, _Out_ uint32 *StringSecurityDescriptorLen)'),
        LocalFree: koffi.load('kernel32.dll').func('void* __stdcall LocalFree(void *hMem)'),
      };
    } catch (e) { loadError = e; }
    return lib;
  }
  function apply(p, sddl) {
    const L = load();
    if (!L) return new Error('protected-store: advapi32 unavailable: ' + String((loadError && loadError.message) || loadError));
    const out = [null]; const sdSize = [0];
    if (!L.ConvertSD(sddl, 1, out, sdSize)) return new Error('protected-store: ConvertStringSecurityDescriptor failed for ' + p);
    const sd = out[0];
    /* Fail closed BEFORE any descriptor consumer runs: a null
     * descriptor here is what dereferenced natively in CI
     * run 4, and a null DACL reaching SetNamedSecurityInfoW
     * with DACL_SECURITY_INFORMATION would pin a NULL DACL —
     * full access to everyone, the opposite of this module. */
    if (!sd) return new Error('protected-store: ConvertStringSecurityDescriptor returned no descriptor for ' + p);
    try {
      const daclOut = [null]; const present = [0]; const defaulted = [0];
      if (!L.GetDacl(sd, present, daclOut, defaulted) || !present[0] || !daclOut[0]) {
        return new Error('protected-store: converted descriptor carries no DACL for ' + p);
      }
      const rc = L.SetNamed(p, 1 /* SE_FILE_OBJECT */, DACL_SECURITY_INFORMATION | PROTECTED_DACL_SECURITY_INFORMATION,
        null, null, daclOut[0], null);
      if (rc !== 0) return new Error('protected-store: SetNamedSecurityInfo failed (' + rc + ') for ' + p);
      return null;
    } finally { try { L.LocalFree(sd); } catch {} }
  }
  return {
    platform, available: true, mechanism: 'koffi-advapi32-sddl',
    secureFile(p) { return apply(p, SDDL_FILE); },
    secureDir(p) { return apply(p, SDDL_DIR); },
    /* BUILD 2055 (WS4): the smallest shared export — the same
     * ConvertSD → GetDacl → SetNamed(PROTECTED_DACL) chain as
     * secureFile/secureDir, with a caller-supplied SDDL (the
     * host log's DACL also grants the owner, unlike the store
     * SDDLs above). Returns null on success or an Error. */
    applySddl(p, sddl) { return apply(p, sddl); },
    verifyProtected(p) {
      const L = load();
      if (!L) return { known: false, protected: false };
      const sdOut = [null];
      const rc = L.GetNamed(p, 1, DACL_SECURITY_INFORMATION, null, null, null, null, sdOut);
      if (rc !== 0 || !sdOut[0]) return { known: false, protected: false };
      try {
        const control = [0]; const rev = [0];
        if (!L.GetControl(sdOut[0], control, rev)) return { known: false, protected: false };
        return { known: true, protected: (control[0] & SE_DACL_PROTECTED) !== 0 };
      } finally { try { L.LocalFree(sdOut[0]); } catch {} }
    },
    /* L-1: read the DACL back as SDDL (trustee list), the
     * verification the protected bit alone cannot give.
     * koffi decodes the returned LPWSTR through a char16
     * view of the LocalAlloc'd buffer; the buffer is freed
     * with LocalFree exactly as the descriptor is. */
    readDacl(p) {
      const L = load();
      if (!L) return { known: false, sddl: null, parsed: null };
      const sdOut = [null];
      const rc = L.GetNamed(p, 1, DACL_SECURITY_INFORMATION, null, null, null, null, sdOut);
      if (rc !== 0 || !sdOut[0]) return { known: false, sddl: null, parsed: null };
      try {
        const strOut = [null]; const strLen = [0];
        if (!L.ConvertToString(sdOut[0], 1, DACL_SECURITY_INFORMATION, strOut, strLen) ||
            !strOut[0]) {
          return { known: false, sddl: null, parsed: null };
        }
        try {
          /* A truncated SDDL would parse as a clean partial
           * DACL — oversize is unknown, never clean. */
          if ((strLen[0] || 0) > 8192) return { known: false, sddl: null, parsed: null };
          const len = Math.max(strLen[0] || 0, 1);
          const decoded = L.koffi.decode(strOut[0], L.koffi.array('char16', len));
          const sddl = (Array.isArray(decoded) ? decoded.join('') : String(decoded || ''))
            .replace(/\0.*$/, '');
          return { known: true, sddl, parsed: parseDaclSddl(sddl) };
        } finally { try { L.LocalFree(strOut[0]); } catch {} }
      } catch { return { known: false, sddl: null, parsed: null }; }
      finally { try { L.LocalFree(sdOut[0]); } catch {} }
    },
  };
}

module.exports = { createProtector, SDDL_FILE, SDDL_DIR, SE_DACL_PROTECTED,
  parseDaclSddl, daclUnauthorizedAces };
