/*
 * Concord JNI shim (build 2197, owner order 2026-12-16).
 *
 * concord-net/concord (GPL-3.0) ships no JNI: its Android
 * form is libconcord.so with a C ABI (concord_start,
 * concord_set_platform_host, concord_open_callback,
 * concord_send, concord_close, concord_adopt_fd) plus a
 * JSON-RPC 2.0 control session. This shim is Ember's own
 * glue (the host's job, per bins/android/src/lib.rs): it
 * attaches core threads to the JVM, forwards the
 * VpnService platform-host callbacks (protect /
 * resolve_uid / resolve_package) to ConcordCore.kt, and
 * delivers RPC messages to Kotlin.
 *
 * Built in CI with the NDK clang against the CI-built
 * libconcord.so (pinned commit); never vendored.
 */
#include <jni.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

/* ---- Concord C ABI (concord-net/concord, pinned) ---- */

typedef struct ConcordPlatformHost {
    void *context;
    bool (*protect)(void *context, int32_t fd);
    int32_t (*resolve_uid)(void *context, int32_t protocol,
                           const char *source, const char *target);
    size_t (*resolve_package)(void *context, int32_t uid,
                              uint8_t *buffer, size_t capacity);
    void (*release)(void *context);
} ConcordPlatformHost;

typedef bool (*ConcordDeliver)(void *context, const uint8_t *data, size_t len);
typedef void (*ConcordRelease)(void *context);

extern int32_t concord_start(void (*on_thread_start)(void *context),
                             void *context);
extern int32_t concord_set_platform_host(const ConcordPlatformHost *host);
extern uint64_t concord_open_callback(ConcordDeliver deliver, void *context,
                                      ConcordRelease release);
extern int32_t concord_send(uint64_t session, const uint8_t *data, size_t len);
extern void concord_close(uint64_t session);
extern uint64_t concord_adopt_fd(int32_t fd);

/* ---- JVM state ---- */

static JavaVM *g_vm = NULL;
/* Build 2200: ConcordCore's callbacks are @JvmStatic in a
 * Kotlin object, so in the packaged dex they are STATIC
 * methods (access 0x0019, dexdump-proven on 2199). The
 * 2197-2199 shim resolved them with GetMethodID and called
 * them with Call*Method (instance dispatch): ART aborts
 * the process on that mismatch, uncatchable from Java --
 * the connect-tap crash with the Concord toggle ON. 2198
 * masked it (R8 renamed the callbacks, GetMethodID
 * returned null, graceful -1); 2199's keep rule unmasked
 * it. Resolve and call them as the static methods they
 * are, on a global class ref. */
static jclass g_core_cls = NULL; /* global ref to ConcordCore class */
static jmethodID g_on_message = NULL;
static jmethodID g_protect = NULL;
static jmethodID g_resolve_uid = NULL;
static jmethodID g_resolve_package = NULL;

static JNIEnv *attach(void) {
    JNIEnv *env = NULL;
    if (g_vm == NULL) return NULL;
    jint rc = (*g_vm)->GetEnv(g_vm, (void **)&env, JNI_VERSION_1_6);
    if (rc == JNI_OK) return env;
    if ((*g_vm)->AttachCurrentThread(g_vm, &env, NULL) != JNI_OK) return NULL;
    return env;
}

/* concord_start thread hook: attach every core thread. */
static void on_thread_start(void *context) {
    (void)context;
    attach();
}

/* ---- platform-host callbacks (any core thread) ---- */

static bool host_protect(void *context, int32_t fd) {
    (void)context;
    JNIEnv *env = attach();
    if (env == NULL || g_core_cls == NULL || g_protect == NULL) return false;
    jboolean r = (*env)->CallStaticBooleanMethod(env, g_core_cls, g_protect, (jint)fd);
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        return false;
    }
    return r == JNI_TRUE;
}

static int32_t host_resolve_uid(void *context, int32_t protocol,
                                const char *source, const char *target) {
    (void)context;
    JNIEnv *env = attach();
    if (env == NULL || g_core_cls == NULL || g_resolve_uid == NULL) return -1;
    if (source == NULL || target == NULL) return -1;
    jstring js = (*env)->NewStringUTF(env, source);
    jstring jt = (*env)->NewStringUTF(env, target);
    if (js == NULL || jt == NULL) {
        if (js) (*env)->DeleteLocalRef(env, js);
        if (jt) (*env)->DeleteLocalRef(env, jt);
        if ((*env)->ExceptionCheck(env)) (*env)->ExceptionClear(env);
        return -1;
    }
    jint r = (*env)->CallStaticIntMethod(env, g_core_cls, g_resolve_uid,
                                   (jint)protocol, js, jt);
    if (js) (*env)->DeleteLocalRef(env, js);
    if (jt) (*env)->DeleteLocalRef(env, jt);
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        return -1;
    }
    return (int32_t)r;
}

static size_t host_resolve_package(void *context, int32_t uid,
                                   uint8_t *buffer, size_t capacity) {
    (void)context;
    JNIEnv *env = attach();
    if (env == NULL || g_core_cls == NULL || g_resolve_package == NULL) return 0;
    if (buffer == NULL || capacity == 0) return 0;
    jstring r = (jstring)(*env)->CallStaticObjectMethod(env, g_core_cls,
                                                  g_resolve_package, (jint)uid);
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        return 0;
    }
    if (r == NULL) return 0;
    const char *utf = (*env)->GetStringUTFChars(env, r, NULL);
    if (utf == NULL) {
        (*env)->DeleteLocalRef(env, r);
        return 0;
    }
    size_t len = strlen(utf);
    /* Never write past capacity; the caller learns the
     * full length from the return value. */
    if (len <= capacity) memcpy(buffer, utf, len);
    (*env)->ReleaseStringUTFChars(env, r, utf);
    (*env)->DeleteLocalRef(env, r);
    return len;
}

/* ---- RPC delivery ---- */

static bool deliver(void *context, const uint8_t *data, size_t len) {
    (void)context;
    if (data == NULL || len > 0x7fffffffu) return false;
    JNIEnv *env = attach();
    if (env == NULL || g_core_cls == NULL || g_on_message == NULL) return false;
    jbyteArray arr = (*env)->NewByteArray(env, (jsize)len);
    if (arr == NULL) {
        if ((*env)->ExceptionCheck(env)) (*env)->ExceptionClear(env);
        return false;
    }
    (*env)->SetByteArrayRegion(env, arr, 0, (jsize)len, (const jbyte *)data);
    (*env)->CallStaticVoidMethod(env, g_core_cls, g_on_message, arr);
    (*env)->DeleteLocalRef(env, arr);
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        return false;
    }
    return true;
}

/* ---- JNI entry points (ConcordCore.kt) ---- */

JNIEXPORT jint JNICALL
Java_com_ralysnd_ember_ConcordCore_nativeStart(JNIEnv *env, jobject thiz) {
    if ((*env)->GetJavaVM(env, &g_vm) != JNI_OK) return -1;
    if (g_core_cls == NULL) {
        jclass cls = (*env)->GetObjectClass(env, thiz);
        if (cls == NULL) {
            if ((*env)->ExceptionCheck(env)) (*env)->ExceptionClear(env);
            return -1;
        }
        g_core_cls = (*env)->NewGlobalRef(env, cls);
        (*env)->DeleteLocalRef(env, cls);
        if (g_core_cls == NULL) {
            if ((*env)->ExceptionCheck(env)) (*env)->ExceptionClear(env);
            return -1;
        }
        g_on_message = (*env)->GetStaticMethodID(env, g_core_cls, "onConcordMessage", "([B)V");
        g_protect = (*env)->GetStaticMethodID(env, g_core_cls, "hostProtect", "(I)Z");
        g_resolve_uid = (*env)->GetStaticMethodID(
            env, g_core_cls, "hostResolveUid",
            "(ILjava/lang/String;Ljava/lang/String;)I");
        g_resolve_package = (*env)->GetStaticMethodID(
            env, g_core_cls, "hostResolvePackage", "(I)Ljava/lang/String;");
        if (g_on_message == NULL || g_protect == NULL ||
            g_resolve_uid == NULL || g_resolve_package == NULL) {
            if ((*env)->ExceptionCheck(env)) (*env)->ExceptionClear(env);
            (*env)->DeleteGlobalRef(env, g_core_cls);
            g_core_cls = NULL;
            return -1;
        }
    }
    int32_t rc = concord_start(on_thread_start, NULL);
    if (rc != 0) return rc;
    ConcordPlatformHost host;
    memset(&host, 0, sizeof(host));
    host.context = NULL;
    host.protect = host_protect;
    host.resolve_uid = host_resolve_uid;
    host.resolve_package = host_resolve_package;
    host.release = NULL;
    return concord_set_platform_host(&host);
}

JNIEXPORT jlong JNICALL
Java_com_ralysnd_ember_ConcordCore_nativeOpen(JNIEnv *env, jobject thiz) {
    (void)env;
    (void)thiz;
    return (jlong)concord_open_callback(deliver, NULL, NULL);
}

JNIEXPORT jint JNICALL
Java_com_ralysnd_ember_ConcordCore_nativeSend(JNIEnv *env, jobject thiz,
                                              jlong session, jbyteArray data) {
    (void)thiz;
    if (session == 0 || data == NULL) return 0;
    jsize len = (*env)->GetArrayLength(env, data);
    if (len < 0) return 0;
    jbyte *bytes = (*env)->GetByteArrayElements(env, data, NULL);
    if (bytes == NULL) {
        if ((*env)->ExceptionCheck(env)) (*env)->ExceptionClear(env);
        return 0;
    }
    int32_t rc = concord_send((uint64_t)session, (const uint8_t *)bytes,
                              (size_t)len);
    (*env)->ReleaseByteArrayElements(env, data, bytes, JNI_ABORT);
    return rc;
}

JNIEXPORT void JNICALL
Java_com_ralysnd_ember_ConcordCore_nativeClose(JNIEnv *env, jobject thiz,
                                               jlong session) {
    (void)env;
    (void)thiz;
    if (session == 0) return;
    concord_close((uint64_t)session);
}
