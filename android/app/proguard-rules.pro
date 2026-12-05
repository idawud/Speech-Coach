# R8 keep rules for release builds (R1-release). The default Android rules and each
# plug-in's consumer rules (flutter_local_notifications brings Gson's) apply as well.

# flutter_local_notifications: the scheduled reminder is stored as JSON (Gson) and
# rebuilt after a reboot by the receivers declared in AndroidManifest.xml.
-keep class com.dexterous.** { *; }

# Flutter's deferred components reference Play Core classes the app does not use.
-dontwarn com.google.android.play.core.**
