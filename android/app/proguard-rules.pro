# R8 / ProGuard rules — Anjuman Gulzar E Qasimi
#
# R8 is enabled for release builds (isMinifyEnabled = true). In 2026 most rules
# ship with the libraries themselves via consumer-rules.pro in their AARs, so
# this file stays deliberately small. Add a rule only after observing a real
# release-build failure — and record why, so nobody removes it later.
#
# ALWAYS smoke-test the release AAB on a physical device before uploading.
# Aggressive shrinking breaks plugins in ways debug builds never reveal.

# ── Keep line numbers so obfuscated crash reports can be symbolicated ──
-keepattributes SourceFile,LineNumberTable
-renamesourcefileattribute SourceFile

# ── Reflection-dependent metadata used by Firebase and Play Services ──
-keepattributes Signature,*Annotation*,EnclosingMethod,InnerClasses

# ── Flutter embedding ──
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.embedding.** { *; }

# ── Firebase / Play Services ──
# Firebase ships consumer rules, but these guard against edge cases in
# Firestore's and Auth's use of reflection for model deserialisation.
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**

# ── Play Integrity (used indirectly by Firebase App Check) ──
-keep class com.google.android.play.core.** { *; }
-dontwarn com.google.android.play.core.**

# ── Suppress warnings for optional desugaring classes ──
-dontwarn java.lang.invoke.**
-dontwarn javax.annotation.**
