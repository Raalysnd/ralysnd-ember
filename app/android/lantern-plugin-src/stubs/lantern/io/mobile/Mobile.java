// Build 2198 (audit H5): compile-time stub of the official
// Lantern gomobile bindings, for CI rebuilds of
// lantern-bridge.dex. Signatures are taken from the shipped
// lantern-plugin.dex method table; the build script verifies
// every lantern.io reference in the built bridge dex against
// that dex before installing it. Stubs are NEVER packaged.
package lantern.io.mobile;
import lantern.io.utils.FlutterEventEmitter;
import lantern.io.utils.Opts;
import lantern.io.utils.PlatformInterface;
import lantern.io.utils.PrivateServerEventListener;
public class Mobile {
    public static void startIPCServer(PlatformInterface p, Opts o) {}
    public static void setupRadiance(Opts o, FlutterEventEmitter e) {}
    public static boolean isRadianceConnected() { return false; }
    public static void closeIPCServer() {}
    public static void setSmartRoutingEnabled(boolean on) {}
    public static void setSplitTunnelingEnabled(boolean on) {}
    public static String getAvailableServers() { return "[]"; }
    public static void startVPN() {}
    public static void connectToServer(String tag) {}
    public static boolean isVPNConnected() { return false; }
    public static String getSelectedServerJSON() { return ""; }
    public static boolean isSmartRoutingEnabled() { return false; }
    public static void addServerManagerInstance(String ip, String port, String token, String tag, PrivateServerEventListener l) {}
    public static void deletePrivateServerByName(String tag) {}
    public static boolean isTagAvailable(String tag) { return false; }
    public static void stopVPN() {}
}
