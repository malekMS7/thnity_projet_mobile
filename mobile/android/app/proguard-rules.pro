# Règles R8 / ProGuard : conservation de Flutter, Tink (FlutterSecureStorage) et suppression des logs de debug
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class com.google.crypto.tink.** { *; }
-dontwarn com.google.errorprone.annotations.**
-dontwarn javax.annotation.**

# Suppression des journaux verbeux Android en build release (MASVS-STORAGE-2)
-assumenosideeffects class android.util.Log {
    public static int d(...);
    public static int v(...);
    public static int i(...);
}
-dontwarn com.google.android.play.core.**
