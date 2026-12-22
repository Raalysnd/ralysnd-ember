// Build 2198 (audit H5): compile-time stub of the official
// Lantern gomobile bindings, for CI rebuilds of
// lantern-bridge.dex. Signatures are taken from the shipped
// lantern-plugin.dex method table; the build script verifies
// every lantern.io reference in the built bridge dex against
// that dex before installing it. Stubs are NEVER packaged.
package lantern.io.utils;
import lantern.io.libbox.ConnectionOwner;
import lantern.io.libbox.InterfaceUpdateListener;
import lantern.io.libbox.LocalDNSTransport;
import lantern.io.libbox.NetworkInterfaceIterator;
import lantern.io.libbox.Notification;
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
}
