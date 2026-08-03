# Drift & SQLite3 FFI rules
-keep class net.sqlcipher.** { *; }
-keep class org.sqlite.** { *; }
-keep class com.simonbinder.sqlite3.** { *; }
-keep class io.simonbinder.sqlite3_flutter_libs.** { *; }

# Just Audio & ExoPlayer rules
-keep class com.ryanheise.just_audio.** { *; }
-keep class com.google.android.exoplayer2.** { *; }
-keep class androidx.media3.** { *; }
