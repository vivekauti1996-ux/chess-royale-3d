# Flutter / plugins
-keep class io.flutter.** { *; }
-dontwarn io.flutter.embedding.**
-dontwarn com.google.android.play.core.**
-keep class com.google.firebase.** { *; }
-dontwarn com.google.firebase.**
# Native Stockfish engine is loaded through FFI; keep plugin classes.
-keep class com.example.** { *; }
-keepclasseswithmembernames class * { native <methods>; }
