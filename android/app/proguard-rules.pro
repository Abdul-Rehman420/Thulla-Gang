# Keep ML Kit classes and all subpackages (fixes release-mode R8 NullPointerException in mobile_scanner)
# mobile_scanner 6.0.11 ships `com.google.mlkit.*` (single wildcard), which omits subpackages such as
# `com.google.mlkit.vision.barcode.**` and `com.google.android.gms.internal.mlkit_vision_barcode.**`.
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_barcode.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_barcode_bundled.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_common.** { *; }
-keep class com.google.android.libraries.barhopper.** { *; }
-keep class com.google.android.odml.** { *; }
-keep class com.google.photos.** { *; }

-keepclassmembers class * extends java.lang.Enum {
    <fields>;
    public static **[] values();
    public static ** valueOf(java.lang.String);
}
