package hev.htproxy;

/**
 * JNI holder for libhevbridge.so — hev-socks5-tunnel
 * 2.17.1 (heiher, MIT), vendored at native-src/hev-socks5-tunnel
 * and NDK-built in build 2155 (the 2153 bridge swap).
 *
 * The .so ships under the name libhevbridge.so, NOT upstream's
 * libhev-socks5-tunnel.so: the WireGuard engine's dependency
 * com.wgtunnel:backend-android-jni already ships its own build
 * under that exact APK path (for com.wgtunnel.hevtunnel), and
 * the two must coexist — registration here is by class in
 * JNI_OnLoad, so the file name is free to differ.
 *
 * Build 2205 (scan finding 30): the file name differing was
 * NOT enough. The vendored libhevbridge.so still carries
 * upstream's DT_SONAME "libhev-socks5-tunnel.so" — the same
 * SONAME as wgtunnel's build. Android's linker identifies a
 * loaded library by SONAME, so whichever hev loaded second
 * in a process got the FIRST one's handle back: its
 * JNI_OnLoad never ran, its natives never registered, and
 * the first native call threw UnsatisfiedLinkError (the
 * V2Ray hev bridge dead after any WireGuard session in the
 * same process, and vice versa). CI therefore rewrites the
 * vendored copy's SONAME to "libhevbridge.so" in place
 * before packaging (.github/workflows/android.yml, "Patch
 * libhevbridge SONAME") and scripts/check-concord-dex.py
 * gates the packaged APK on no two libraries sharing a
 * SONAME. Do not "fix" the vendored bytes by hand — the
 * rewrite is a CI step so the vendored artifact stays
 * byte-identical to its recorded provenance.
 *
 * The native side (src/hev-jni.c) registers its natives on
 * exactly this class in JNI_OnLoad — PKGNAME/CLSNAME default to
 * hev/htproxy/TProxyService — so the package, the class name,
 * the method names and the signatures below are a contract
 * with the vendored .so. Do not rename or re-shape them.
 *
 * Semantics (hev-jni.c, read firsthand in the 2153 terrain
 * audit): start spawns hev's own pthread running the tunnel
 * and returns at once; it refuses (false) while an instance
 * is already running, WITHOUT consuming the fd. Stop signals
 * quit and joins the thread synchronously — when it returns,
 * the tunnel is fully dead. The fd handed to start is closed
 * by the native side on teardown, so callers pass a dup (see
 * HevTunManager).
 */
public final class TProxyService {

    static {
        System.loadLibrary("hevbridge");
    }

    private TProxyService() {
    }

    public static native boolean TProxyStartService(String configPath, int fd);

    public static native boolean TProxyStopService();

    public static native boolean TProxyIsRunning();

    public static native long[] TProxyGetStats();
}
