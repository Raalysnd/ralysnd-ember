// Build 2198 (audit H5): compile-time stub of the official
// Lantern gomobile bindings, for CI rebuilds of
// lantern-bridge.dex. Signatures are taken from the shipped
// lantern-plugin.dex method table; the build script verifies
// every lantern.io reference in the built bridge dex against
// that dex before installing it. Stubs are NEVER packaged.
package lantern.io.libbox;
public class NetworkInterface { public void setName(String v) {} public void setIndex(int v) {} public void setMTU(int v) {} public void setAddresses(StringIterator v) {} public void setDNSServer(StringIterator v) {} public void setFlags(int v) {} public void setMetered(boolean v) {} public void setType(int v) {} }
