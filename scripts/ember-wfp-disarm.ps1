# REPAIR 2091 (rescan 2090 Medium 18): static WFP kill-switch
# disarm that works even when ember-killswitch.exe is gone from
# the install tree. The uninstaller extracts this script
# ([Files] dontcopy in firefox-vpn.iss) and runs it when the
# helper is missing; the CI smoke runs it directly against an
# armed switch to prove it. It removes ONLY Ember's kill-switch
# filters (provider GUID below, core/internal/wfp
# killSwitchProviderKey — keep in sync), then Ember's sublayer
# and provider, and verifies by re-reading the filter list.
# Exit 0 only when no Ember filter remains; anything else
# throws (non-zero exit) so the caller fails loudly instead of
# leaving the machine blocked behind a silent skip.
$ErrorActionPreference = 'Stop'
$provider = '{39d4a7b2-6c1e-4f8a-9b27-51d0843ec619}'
$sublayer = '{51be08d4-93a7-42c5-8f6d-2ab97014e53c}'

function Get-EmberFilterIds {
    # netsh wfp show filters writes filters.xml into the
    # working directory, never stdout — run it beside this
    # script (the uninstaller's {tmp}, or a temp dir in CI).
    $dir = Split-Path $PSCommandPath
    if (-not $dir) { $dir = $env:TEMP }
    Push-Location $dir
    try {
        Remove-Item filters.xml -ErrorAction SilentlyContinue
        & netsh.exe wfp show filters | Out-Null
        if (-not (Test-Path filters.xml)) {
            throw 'netsh wfp show filters produced no filters.xml'
        }
        $xml = Get-Content filters.xml -Raw
    } finally {
        Pop-Location
    }
    $ids = @()
    foreach ($item in ($xml -split '<item>')) {
        if ($item -match [regex]::Escape($provider)) {
            if ($item -match '<filterId>(\d+)</filterId>') {
                $ids += [uint64]$Matches[1]
            } else {
                throw 'an Ember kill-switch filter has no filterId in the netsh output'
            }
        }
    }
    return $ids
}

$ids = @(Get-EmberFilterIds)
if ($ids.Count -eq 0) {
    Write-Output 'DISARMED none-present'
    exit 0
}

Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class EmberFwpm {
    [DllImport("fwpuclnt.dll")] public static extern uint FwpmEngineOpen0(IntPtr serverName, uint authnService, IntPtr authIdentity, IntPtr session, out IntPtr engine);
    [DllImport("fwpuclnt.dll")] public static extern uint FwpmEngineClose0(IntPtr engine);
    [DllImport("fwpuclnt.dll")] public static extern uint FwpmFilterDeleteById0(IntPtr engine, ulong id);
    [DllImport("fwpuclnt.dll")] public static extern uint FwpmSubLayerDeleteByKey0(IntPtr engine, ref Guid key);
    [DllImport("fwpuclnt.dll")] public static extern uint FwpmProviderDeleteByKey0(IntPtr engine, ref Guid key);
}
'@

$engine = [IntPtr]::Zero
# RPC_C_AUTHN_WINNT = 10, the same engine-open shape the Go
# helper uses (openKillSwitchEngine).
$rc = [EmberFwpm]::FwpmEngineOpen0([IntPtr]::Zero, 10, [IntPtr]::Zero, [IntPtr]::Zero, [ref]$engine)
if ($rc -ne 0) { throw "FwpmEngineOpen0 failed: $rc" }
try {
    foreach ($id in $ids) {
        $rc = [EmberFwpm]::FwpmFilterDeleteById0($engine, $id)
        if ($rc -ne 0) { throw "FwpmFilterDeleteById0($id) failed: $rc" }
    }
    $sub = [Guid]$sublayer
    $rc = [EmberFwpm]::FwpmSubLayerDeleteByKey0($engine, [ref]$sub)
    # 0x80320007 = FWP_E_SUBLAYER_NOT_FOUND: already gone is fine.
    if ($rc -ne 0 -and $rc -ne 0x80320007) { throw "FwpmSubLayerDeleteByKey0 failed: $rc" }
    $prov = [Guid]$provider
    $rc = [EmberFwpm]::FwpmProviderDeleteByKey0($engine, [ref]$prov)
    # 0x80320005 = FWP_E_PROVIDER_NOT_FOUND: already gone is fine.
    if ($rc -ne 0 -and $rc -ne 0x80320005) { throw "FwpmProviderDeleteByKey0 failed: $rc" }
} finally {
    [EmberFwpm]::FwpmEngineClose0($engine) | Out-Null
}

$left = @(Get-EmberFilterIds)
if ($left.Count -ne 0) {
    throw "kill-switch filters still present after disarm: $($left -join ',')"
}
Write-Output "DISARMED $($ids.Count) filter(s) removed"
exit 0
