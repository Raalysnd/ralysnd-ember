// Build 2229: compile-time stub of the official Lantern
// v11.0.1 gomobile bindings, for CI rebuilds of
// lantern-bridge.dex. Signatures are taken from the shipped
// lantern-plugin.dex method table; the build script verifies
// every lantern.io reference in the built bridge dex against
// that dex before installing it. Stubs are NEVER packaged.
package lantern.io.libbox;
public interface TunOptions {
    int getMTU(); boolean getAutoRoute();
    // v11.0.1: the DNS server address is an iterator now,
    // and the DNS mode rides beside it (was StringBox).
    StringBox getDNSMode(); StringIterator getDNSServerAddress();
    RoutePrefixIterator getInet4Address(); RoutePrefixIterator getInet6Address();
    RoutePrefixIterator getInet4RouteAddress(); RoutePrefixIterator getInet6RouteAddress();
    RoutePrefixIterator getInet4RouteExcludeAddress(); RoutePrefixIterator getInet6RouteExcludeAddress();
    RoutePrefixIterator getInet4RouteRange(); RoutePrefixIterator getInet6RouteRange();
}
