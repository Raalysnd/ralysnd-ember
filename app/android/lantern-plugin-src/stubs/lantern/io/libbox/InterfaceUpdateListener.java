// Build 2229: compile-time stub of the official Lantern
// v11.0.1 gomobile bindings, for CI rebuilds of
// lantern-bridge.dex. Signatures are taken from the shipped
// lantern-plugin.dex method table; the build script verifies
// every lantern.io reference in the built bridge dex against
// that dex before installing it. Stubs are NEVER packaged.
package lantern.io.libbox;
public interface InterfaceUpdateListener {
    void updateDefaultInterface(String name, int index, boolean expensive, boolean constrained);
    // v11.0.1 addition.
    void updateNetworkPath(String path);
}
