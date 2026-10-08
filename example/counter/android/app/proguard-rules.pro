# These JVM entry points are resolved by the Natively C ABI shim by name.
-keep class com.natively.android.NativelyAndroidBridge {
    public static int applyMutations(java.nio.ByteBuffer);
    public static long measureText(java.nio.ByteBuffer, java.nio.ByteBuffer);
    public static int mountContentRoot(long);
    public static long navigationEpoch();
    public static void reset();
    public static long viewCount();
    public static int triggerEvent(long, java.lang.String);
    public static int isHostReady();
    public static int getEnvironment(java.nio.ByteBuffer);
    public static int clipboardSetText(java.lang.String);
    public static java.lang.String clipboardGetText();
    public static int clipboardHasText();
    public static native void nativeDispatchEvent(long, java.lang.String, byte[]);
    public static native void nativeClearEventDispatcher();
}
