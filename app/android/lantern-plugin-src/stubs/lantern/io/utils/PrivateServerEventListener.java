// Build 2198 (audit H5): compile-time stub of the official
// Lantern gomobile bindings, for CI rebuilds of
// lantern-bridge.dex. Signatures are taken from the shipped
// lantern-plugin.dex method table; the build script verifies
// every lantern.io reference in the built bridge dex against
// that dex before installing it. Stubs are NEVER packaged.
package lantern.io.utils;
public interface PrivateServerEventListener { void onError(String error); void onPrivateServerEvent(String event); void openBrowser(String url); }
