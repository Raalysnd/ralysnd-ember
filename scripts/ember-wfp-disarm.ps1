# REPAIR 2091 (rescan 2090 Medium 18): static WFP kill-switch
# disarm that works even when ember-killswitch.exe is gone from
# the install tree. This script ships as an installed file
# ({app}\ember-wfp-disarm.ps1, [Files] in firefox-vpn.iss —
# Inno forbids extracting a dontcopy file during uninstall,
# CI 50090088776); the uninstaller copies it into its
# ACL-locked folder, hash-verifies it, and runs it when the
# helper state is unknown. The CI smoke runs it directly
# against an armed switch to prove it. It removes ONLY
# Ember's kill-switch
# filters (provider GUID below, core/internal/wfp
# killSwitchProviderKey — keep in sync), then Ember's sublayer
# and provider, and verifies by re-reading the filter list.
# Exit 0 only when no Ember filter remains; anything else
# throws (non-zero exit) so the caller fails loudly instead of
# leaving the machine blocked behind a silent skip.
$ErrorActionPreference = 'Stop'
$provider = '{39d4a7b2-6c1e-4f8a-9b27-51d0843ec619}'
$sublayer = '{51be08d4-93a7-42c5-8f6d-2ab97014e53c}'
# REPAIR 2093 CI fix (run 50141676409): the FWP_E_*_NOT_FOUND
# codes MUST be written as decimal [uint32], never as hex
# literals. PowerShell parses an 8-digit hex literal whose
# first digit is 8-F as a NEGATIVE [int32] (0x80320007 is
# -2144206841), while the P/Invoke return below is [uint32]
# 2150760455 — the two never compare equal, so "already
# gone" was never recognised. That was dormant while the
# script early-exited on no filters; REPAIR 2092 Low 7 made
# the provider/sublayer delete unconditional, so a clean
# machine (nothing armed, nothing registered — the normal
# uninstall) threw on FWP_E_SUBLAYER_NOT_FOUND, exited 1,
# and DisarmKillSwitchOrAbort aborted the silent uninstall
# (Runtime error 125:1035). The 'u' literal suffix that
# would fix the hex form needs PowerShell 6.2+; the
# uninstaller runs Windows PowerShell 5.1 (powershell.exe),
# so decimal casts are the only shape that works in both.
$fwpmFilterNotFound = [uint32]2150760451   # 0x80320003 FWP_E_FILTER_NOT_FOUND
$fwpmProviderNotFound = [uint32]2150760453 # 0x80320005 FWP_E_PROVIDER_NOT_FOUND
$fwpmSublayerNotFound = [uint32]2150760455 # 0x80320007 FWP_E_SUBLAYER_NOT_FOUND

function Get-EmberFilterIds {
    # netsh wfp show filters writes filters.xml into the
    # working directory, never stdout — run it beside this
    # script (the uninstaller's ACL-locked folder, or the
    # repo scripts folder in CI).
    $dir = Split-Path $PSCommandPath
    if (-not $dir) { $dir = $env:TEMP }
    Push-Location $dir
    try {
        Remove-Item filters.xml -ErrorAction SilentlyContinue
        & netsh.exe wfp show filters | Out-Null
        if (-not (Test-Path filters.xml)) {
            throw 'netsh wfp show filters produced no filters.xml'
        }
        $filterPath = (Resolve-Path filters.xml).Path
    } finally {
        Pop-Location
    }
    # Parse filters.xml as XML, never by splitting the text
    # on '<item>' (CI 50082748045): a filter item nests its
    # condition <item>s between providerKey and filterId,
    # and provider/sublayer definition items carry the Ember
    # provider GUID with no filterId at all, so a text chunk
    # matching the GUID need not be a filter, nor contain
    # its filterId. A real filter entry is an <item> whose
    # direct children include providerKey plus filterKey
    # (or layerKey/action); definition items and condition
    # items have none of those filter children and are
    # ignored. DTDs are prohibited: this script runs
    # elevated and netsh never emits one.
    $settings = New-Object System.Xml.XmlReaderSettings
    $settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
    $settings.XmlResolver = $null
    $reader = [System.Xml.XmlReader]::Create($filterPath, $settings)
    try {
        $doc = New-Object System.Xml.XmlDocument
        $doc.XmlResolver = $null
        $doc.Load($reader)
    } finally {
        $reader.Dispose()
    }
    $ids = @()
    foreach ($item in $doc.SelectNodes('//item[providerKey and (filterKey or layerKey or action)]')) {
        if ($item.SelectSingleNode('providerKey').InnerText.Trim() -ine $provider) {
            continue
        }
        $idNode = $item.SelectSingleNode('filterId')
        if (-not $idNode -or $idNode.InnerText.Trim() -notmatch '^\d+$') {
            throw 'an Ember kill-switch filter has no filterId in the netsh output'
        }
        $id = [uint64]$idNode.InnerText.Trim()
        if ($id -eq 0) {
            throw 'an Ember kill-switch filter has no filterId in the netsh output'
        }
        $ids += $id
    }
    return $ids
}

$ids = @(Get-EmberFilterIds)
# REPAIR 2092 (rescan 2091 lane D Low 7): no filters does
# not mean nothing is left — an earlier disarm (or a crash
# between filter and provider deletion) can leave the
# empty Ember provider/sublayer registered. The delete
# below therefore runs either way; not-found is fine.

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
        # FILTER_NOT_FOUND: the filter vanished between the
        # enumeration above and this delete — already gone is
        # fine, and the re-read below is the verdict either
        # way. Any other code is a real armed failure: throw,
        # so the uninstall aborts instead of deleting files
        # behind a live kill switch.
        if ($rc -ne 0 -and $rc -ne $fwpmFilterNotFound) { throw "FwpmFilterDeleteById0($id) failed: $rc (0x$($rc.ToString('X8')))" }
    }
    $sub = [Guid]$sublayer
    $rc = [EmberFwpm]::FwpmSubLayerDeleteByKey0($engine, [ref]$sub)
    # SUBLAYER_NOT_FOUND: already gone is fine — including
    # the none-present machine, where nothing was ever
    # registered. Any other code still throws.
    if ($rc -ne 0 -and $rc -ne $fwpmSublayerNotFound) { throw "FwpmSubLayerDeleteByKey0 failed: $rc (0x$($rc.ToString('X8')))" }
    $prov = [Guid]$provider
    $rc = [EmberFwpm]::FwpmProviderDeleteByKey0($engine, [ref]$prov)
    # PROVIDER_NOT_FOUND: already gone is fine, as above.
    if ($rc -ne 0 -and $rc -ne $fwpmProviderNotFound) { throw "FwpmProviderDeleteByKey0 failed: $rc (0x$($rc.ToString('X8')))" }
} finally {
    [EmberFwpm]::FwpmEngineClose0($engine) | Out-Null
}

$left = @(Get-EmberFilterIds)
if ($left.Count -ne 0) {
    throw "kill-switch filters still present after disarm: $($left -join ',')"
}
if ($ids.Count -eq 0) {
    Write-Output 'DISARMED none-present (empty provider/sublayer removed)'
} else {
    Write-Output "DISARMED $($ids.Count) filter(s) removed"
}
exit 0
