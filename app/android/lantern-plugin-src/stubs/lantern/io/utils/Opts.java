// Build 2198 (audit H5): compile-time stub of the official
// Lantern gomobile bindings, for CI rebuilds of
// lantern-bridge.dex. Signatures are taken from the shipped
// lantern-plugin.dex method table; the build script verifies
// every lantern.io reference in the built bridge dex against
// that dex before installing it. Stubs are NEVER packaged.
package lantern.io.utils;
public class Opts {
    public void setDataDir(String v) {} public void setLogDir(String v) {}
    public void setLogLevel(String v) {} public void setDeviceid(String v) {}
    public void setAppVersion(String v) {} public void setLocale(String v) {}
    public void setTimeZone(String v) {} public void setEnv(String v) {}
    public void setTelemetryConsent(boolean v) {}
    public void setPlatform(PlatformInterface v) {}
}
