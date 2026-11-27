# Protect SQLite
-keep class io.flutter.plugins.urllauncher.** { *; }
-keep class com.tekartik.sqflite.** { *; }

# Protect TFLite
-keep class org.tensorflow.lite.** { *; }
-keep class org.tensorflow.lite.support.** { *; }

# Protect Google ML Kit
-keep class com.google.mlkit.** { *; }