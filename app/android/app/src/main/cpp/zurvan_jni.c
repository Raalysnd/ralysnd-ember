/*
 * Zurvan JNI shim (build 2228).
 *
 * Zurvan (Zurvan-Core/Zurvan, AGPL-3.0, Rust core v0.1.0)
 * ships a C ABI (crates/zurvan-ffi/include/zurvan.h) and
 * a JNA-based Kotlin binding upstream; Ember has no JNA,
 * so this shim is Ember's own glue (the Concord shape):
 * thin JNI entry points for ZurvanCore.kt forwarding to
 * libzurvan.so. No callbacks cross here — socket protect
 * rides the SCM_RIGHTS protect socket
 * (zurvan_set_protect_path), exactly upstream's Android
 * contract.
 *
 * Built in CI with the NDK clang against the CI-built
 * libzurvan.so (pinned commit); never vendored.
 */
#include <jni.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

/* ---- Zurvan C ABI (zurvan-ffi/include/zurvan.h, pinned) ---- */

extern int zurvan_start_live(const char *config_utf8, int bind_sockets);
extern int zurvan_attach_tun_fd(int fd);
extern int zurvan_set_protect_path(const char *path_utf8);
extern char *zurvan_query_stats(void);
extern char *zurvan_ping_uri(const char *uri_utf8, uint64_t timeout_ms);
extern const char *zurvan_version(void);
extern int zurvan_stop(void);
extern void zurvan_free_string(char *ptr);

/* ---- helpers ---- */

/* Copies a core-owned string into a Java string and
 * frees the core allocation. NULL in, NULL out. */
static jstring take_core_string(JNIEnv *env, char *ptr) {
    if (ptr == NULL) return NULL;
    jstring out = (*env)->NewStringUTF(env, ptr);
    zurvan_free_string(ptr);
    if (out == NULL && (*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
    }
    return out;
}

/* ---- JNI entry points (ZurvanCore.kt) ---- */

JNIEXPORT jint JNICALL
Java_com_ralysnd_ember_ZurvanCore_nativeStartLive(JNIEnv *env, jobject thiz,
                                                  jstring config) {
    (void)thiz;
    if (config == NULL) return -1;
    const char *utf = (*env)->GetStringUTFChars(env, config, NULL);
    if (utf == NULL) {
        if ((*env)->ExceptionCheck(env)) (*env)->ExceptionClear(env);
        return -1;
    }
    /* bind_sockets=1: the mixed inbound really binds (the
     * traffic proof probes through it). */
    int rc = zurvan_start_live(utf, 1);
    (*env)->ReleaseStringUTFChars(env, config, utf);
    return rc;
}

JNIEXPORT jint JNICALL
Java_com_ralysnd_ember_ZurvanCore_nativeAttachTunFd(JNIEnv *env, jobject thiz,
                                                    jint fd) {
    (void)env;
    (void)thiz;
    return zurvan_attach_tun_fd((int)fd);
}

JNIEXPORT jint JNICALL
Java_com_ralysnd_ember_ZurvanCore_nativeSetProtectPath(JNIEnv *env,
                                                       jobject thiz,
                                                       jstring path) {
    (void)thiz;
    if (path == NULL) return zurvan_set_protect_path(NULL);
    const char *utf = (*env)->GetStringUTFChars(env, path, NULL);
    if (utf == NULL) {
        if ((*env)->ExceptionCheck(env)) (*env)->ExceptionClear(env);
        return -1;
    }
    int rc = zurvan_set_protect_path(utf);
    (*env)->ReleaseStringUTFChars(env, path, utf);
    return rc;
}

JNIEXPORT jstring JNICALL
Java_com_ralysnd_ember_ZurvanCore_nativeQueryStats(JNIEnv *env, jobject thiz) {
    (void)thiz;
    return take_core_string(env, zurvan_query_stats());
}

JNIEXPORT jstring JNICALL
Java_com_ralysnd_ember_ZurvanCore_nativePingUri(JNIEnv *env, jobject thiz,
                                                jstring uri, jlong timeout_ms) {
    (void)thiz;
    if (uri == NULL) return NULL;
    const char *utf = (*env)->GetStringUTFChars(env, uri, NULL);
    if (utf == NULL) {
        if ((*env)->ExceptionCheck(env)) (*env)->ExceptionClear(env);
        return NULL;
    }
    char *out = zurvan_ping_uri(utf, (uint64_t)timeout_ms);
    (*env)->ReleaseStringUTFChars(env, uri, utf);
    return take_core_string(env, out);
}

JNIEXPORT jstring JNICALL
Java_com_ralysnd_ember_ZurvanCore_nativeVersion(JNIEnv *env, jobject thiz) {
    (void)thiz;
    const char *version = zurvan_version();
    if (version == NULL) return NULL;
    jstring out = (*env)->NewStringUTF(env, version);
    if (out == NULL && (*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
    }
    return out;
}

JNIEXPORT jint JNICALL
Java_com_ralysnd_ember_ZurvanCore_nativeStop(JNIEnv *env, jobject thiz) {
    (void)env;
    (void)thiz;
    return zurvan_stop();
}
