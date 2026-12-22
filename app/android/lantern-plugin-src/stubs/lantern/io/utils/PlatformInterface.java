// Build 2229: compile-time stub of the official Lantern
// v11.0.1 gomobile bindings, for CI rebuilds of
// lantern-bridge.dex. Signatures are taken from the shipped
// lantern-plugin.dex method table; the build script verifies
// every lantern.io reference in the built bridge dex against
// that dex before installing it. Stubs are NEVER packaged.
package lantern.io.utils;
import lantern.io.libbox.BridgeOptions;
import lantern.io.libbox.BridgeSession;
import lantern.io.libbox.ConnectionOwner;
import lantern.io.libbox.InterfaceUpdateListener;
import lantern.io.libbox.LocalDNSTransport;
import lantern.io.libbox.NeighborUpdateListener;
import lantern.io.libbox.NetworkInterfaceIterator;
import lantern.io.libbox.Notification;
import lantern.io.libbox.PlatformUser;
import lantern.io.libbox.ShellSession;
import lantern.io.libbox.StringIterator;
import lantern.io.libbox.TunOptions;
import lantern.io.libbox.WIFIState;
public interface PlatformInterface {
    boolean usePlatformAutoDetectInterfaceControl();
    void autoDetectInterfaceControl(int fd) throws Exception;
    int openTun(TunOptions options) throws Exception;
    void postServiceClose();
    void restartService() throws Exception;
    void startDefaultInterfaceMonitor(InterfaceUpdateListener listener) throws Exception;
    void closeDefaultInterfaceMonitor(InterfaceUpdateListener listener);
    NetworkInterfaceIterator getInterfaces() throws Exception;
    ConnectionOwner findConnectionOwner(int protocol, String source, int sourcePort, String destination, int destinationPort) throws Exception;
    LocalDNSTransport localDNSTransport();
    boolean includeAllNetworks();
    boolean underNetworkExtension();
    boolean useProcFS();
    void clearDNSCache();
    WIFIState readWIFIState();
    void sendNotification(Notification notification);
    StringIterator systemCertificates();
    // Build 2229 (official v11.0.1, sing-box 1.14): the
    // interface grew these; the bridge implements them in
    // the official client's unsupported/no-op shape.
    void cancelNotification(String tag, int id);
    void checkPlatformShell();
    void startNeighborMonitor(NeighborUpdateListener listener);
    void closeNeighborMonitor(NeighborUpdateListener listener);
    BridgeSession createBridge(BridgeOptions options);
    String lookupSFTPServer();
    PlatformUser lookupUser(String username);
    ShellSession openShellSession(PlatformUser user, String command, StringIterator env, String term, int rows, int cols);
    String readSystemSSHHostKey();
    void registerMyInterface(String name);
    String tailscaleHostname();
    boolean usePlatformBridge();
    boolean usePlatformShell();
}
