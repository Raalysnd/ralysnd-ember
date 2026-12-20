# Build 2028: the OpenVPN bridge resolves the Session
# callback methods BY NAME from native code (GetMethodID on
# configureTun / addAddress / addRoute / addDns /
# addSearchDomain / establishTun / onCoreEvent /
# onCoreTraffic / onCoreLog). R8 cannot see those calls, and
# in builds 2025-2027 it removed every one of them from the
# shipped dex as "unused" — the lookups then failed on device
# with a pending NoSuchMethodError and ART aborted the
# process inside run()'s preamble (the connect-start SIGABRT;
# research_notes/re-2028-openvpn/report.md). MLM's working app
# keeps exactly this surface; so do we. Any new native-called
# class or method must be added here AND to the packaged
# gate's dex contract check.
-keep class com.ralysnd.ember.OpenVpnNative { *; }
-keep class com.ralysnd.ember.OpenVpnService { *; }
-keep class com.ralysnd.ember.OpenVpnService$Session { *; }
-keepclassmembers class com.ralysnd.ember.OpenVpnService$Session { *; }
# The JNI entry points themselves (evaluate/create/run/stop/
# release/setBreadcrumbFile are `external fun` on the kept
# object; this is the standard belt-and-braces for them).
-keepclasseswithmembernames class * {
    native <methods>;
}

# Build 2091: the MLM transplant's AAR is back, so MLM's
# own keep rules for it return (its proguard-rules.pro,
# verbatim in substance): the gomobile library's classes
# are referenced by name from native code (the
# Tun2SocksJniLoader class is found by JNI_OnLoad's
# FindClass — R8 must not rename or strip it), and the
# recovered wrapper's dangling references (wf.c / w3.z /
# f0.a — classes the recovery renamed away) fail the build
# without the dontwarns below. R8's own generated rule for
# the 2091 build is -dontwarn f0.a; wf.c and w3.z are the
# other two names from the 2069-era set that shipped with
# this AAR in builds 2069–2088.
-keep class ca.psiphon.** { *; }
-keep class pg.** { *; }
-keep class psi.** { *; }
-dontwarn ca.psiphon.**
-dontwarn pg.**
-dontwarn psi.**
# Build 2123 (S-1): the recovery's "dangling references" are dangling
# no longer — libs/wf.jar now DEFINES wf.* and the R8 outline hosts
# the AAR references (see libs/wf-sources/PROVENANCE.md), so the 2091
# -dontwarn f0.a / wf.c / w3.z silencer rules are REMOVED and the
# bundled classes are kept whole instead (the AAR reaches them only
# through bytecode references R8 must not rename or strip):
-keep class wf.** { *; }
-keep class ug.b { *; }
-keep class a6.w0 { *; }
-keep class f0.a { *; }
-keep class w3.z { *; }
-keep class androidx.compose.foundation.gestures.d2 { *; }
-keep class org.telegram.ui.Cells.r3 { *; }
# Nothing else is warned off: with ug.b shimmed (PROVENANCE.md), the
# jar's classes reference no type outside wf.jar + the framework.
# The sidecar (build 2089) is retired from the start path and
# PsiphonBoxCore.kt was DELETED in 2205 (scan finding 77: dead
# code, zero callers, libpsiphonbox.so long gone from jniLibs;
# R8 already stripped the class from the packaged dex).

# Build 2156 (URnetwork engine): the vendor SDK's gomobile
# classes are proxied and called BY NAME from native code
# (the whole com.bringyour.sdk surface plus the shaded ur.*
# runtime) — R8 must not rename or strip any of it, exactly
# as with the Psiphon AAR above. The vendor AAR's own
# proguard.txt carries the same keeps (rewritten for the
# shaded package); this is the belt-and-braces copy.
-keep class com.bringyour.sdk.** { *; }
-keep class ur.** { *; }

# Build 2199 (2198 packaged-dex proof): the Concord JNI
# shim (cpp/concord_jni.c) resolves ConcordCore's callbacks
# BY NAME from native code — GetMethodID on hostProtect /
# hostResolveUid / hostResolvePackage / onConcordMessage,
# and the nativeStart/nativeOpen/nativeSend/nativeClose
# entry points bind by class+method name. No keep rule
# existed, so R8 renamed every callback in the packaged
# 2198 dex (0 occurrences of any of the four names):
# nativeStart's GetMethodID returned null and Concord
# could never start, on any device, however healthy the
# .so. The OpenVpnNative pattern above is the proven
# shape; scripts/check-concord-dex.py gates the packaged
# APK on these exact strings so the class cannot regress
# silently again.
-keep class com.ralysnd.ember.ConcordCore { *; }

# Build 2201 (JNI/R8 audit of packaged 2199 dex): three more
# by-name native/reflective contracts R8 renamed or stripped.
# - hev.htproxy.TProxyService: libhevbridge.so JNI_OnLoad
#   RegisterNatives all 4 natives; TProxyGetStats was stripped
#   as unused, so loadLibrary("hevbridge") fails and the hev
#   bridge is silently dead.
# - Tun2SocksManager.logTun2Socks: passed BY STRING to native
#   FindClass/GetStaticMethodID; class+method renamed, Psiphon
#   native logger dead.
# - SmartIranNative (+$EffectiveSets): Lantern bridge dex
#   reflectively loads it by name; renamed, Smart-Iran sets
#   never merged for Lantern.
# scripts/check-concord-dex.py now gates these defined methods
# in the packaged dex too.
-keep class hev.htproxy.TProxyService { *; }
-keep class com.ralysnd.ember.Tun2SocksManager { *; }
-keep class com.ralysnd.ember.SmartIranNative { *; }
-keep class com.ralysnd.ember.SmartIranNative$EffectiveSets { *; }

# Build 2202 (2201 audit residual): Gson reflective DTOs.
# Arena panels parse API JSON with Gson reflection
# (MlmApiManager, StudioHttpApi generic request<T>): field
# identity comes from @SerializedName values and, for
# unannotated fields, the field NAME. No keep rules existed,
# so R8 stripped the annotations and renamed classes/fields
# in the packaged dex (2201 proof: SerializedName descriptor,
# limit_gb, proxy_ip, quota_bytes, MlmUser/UserDto descriptors
# all absent) — every annotated field parsed as null.
# Manual-JSONObject models elsewhere are unaffected.
# scripts/check-concord-dex.py gates the packaged APK on the
# annotation descriptor, serialized names and DTO fields.
-keepattributes Signature,*Annotation*
-keepclassmembers class * {
    @com.google.gson.annotations.SerializedName <fields>;
}
-keep class com.ralysnd.ember.arena.*Dto { *; }
-keep class com.ralysnd.ember.arena.StudioHttpApi$Pool*Dto { *; }
-keep class com.ralysnd.ember.arena.MlmUsersResponse { *; }
-keep class com.ralysnd.ember.arena.MlmUser { *; }
-keep class com.ralysnd.ember.arena.MlmCreateUserRequest { *; }
-keep class com.ralysnd.ember.arena.MlmUpdateUserRequest { *; }
-keep class com.ralysnd.ember.arena.MlmToggleUserRequest { *; }
-keep class com.ralysnd.ember.arena.MlmProxySettings { *; }
-keep class com.ralysnd.ember.arena.MlmProxySettingsRequest { *; }
-keep class com.ralysnd.ember.arena.MlmSuccessResponse { *; }
-keep class com.ralysnd.ember.arena.MlmLoginRequest { *; }
-keep class com.google.gson.annotations.SerializedName { *; }
-keepclassmembers class com.ralysnd.ember.arena.*Dto {
    <fields>;
}
-keepclassmembers class com.ralysnd.ember.arena.StudioHttpApi$Pool*Dto {
    <fields>;
}
-keepclassmembers class com.ralysnd.ember.arena.Mlm* {
    <fields>;
}

# Build 2205 (scan finding 97): the Arena enums persist by
# NAME — ArenaModels.kt writes ArenaMode.name / ArenaFail.name
# into the stored session JSON and reads them back with
# valueOf(). They worked in 2204 only because R8 happened to
# keep the constants; there was no explicit keep, so a future
# R8 could rename/strip a constant and every stored session
# would silently lose its mode/fail reason. Keep the three
# ArenaModels enums (ArenaMode, ArenaFail, Category) whole;
# scripts/check-concord-dex.py gates the packaged dex on the
# class descriptors and every constant name.
-keep class com.ralysnd.ember.arena.ArenaMode { *; }
-keep class com.ralysnd.ember.arena.ArenaFail { *; }
-keep class com.ralysnd.ember.arena.Category { *; }
-keepclassmembers enum com.ralysnd.ember.arena.ArenaMode {
    public static **[] values();
    public static ** valueOf(java.lang.String);
}
-keepclassmembers enum com.ralysnd.ember.arena.ArenaFail {
    public static **[] values();
    public static ** valueOf(java.lang.String);
}
-keepclassmembers enum com.ralysnd.ember.arena.Category {
    public static **[] values();
    public static ** valueOf(java.lang.String);
}

# Build 2209 (Qeli): libqeli.so resolves its JNI entry
# points by class name (Java_com_qeli_TransportCore_*,
# Java_com_qeli_ConfigCore_*) — R8 must not rename or
# shrink the com.qeli owner classes, and QeliVpnService
# is named from the manifest + EngineClaim intents.
-keep class com.qeli.** { *; }
-keep class com.ralysnd.ember.QeliVpnService { *; }

# Build 2228 (Zurvan): the JNI shim (cpp/zurvan_jni.c)
# resolves ZurvanCore's native methods by class name
# (Java_com_ralysnd_ember_ZurvanCore_*) — R8 must not
# rename or shrink the owner class, and ZurvanVpnService
# is named from the manifest + EngineClaim intents.
-keep class com.ralysnd.ember.ZurvanCore { *; }
-keep class com.ralysnd.ember.ZurvanVpnService { *; }
