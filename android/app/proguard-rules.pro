# Flutter wrapper & JNI
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Dillia native receivers & activity
-keep class com.dillia.dillia.** { *; }

# SQLite / Drift FFI
-keep class org.sqlite.** { *; }
-dontwarn org.sqlite.**

# RevenueCat / Play Billing
-keep class com.revenuecat.purchases.** { *; }
-keep class com.android.billingclient.** { *; }

# Google Mobile Ads & UMP
-keep class com.google.android.gms.ads.** { *; }
-keep class com.google.android.ump.** { *; }

# Firebase & Crashlytics satir numaralari
-keepattributes SourceFile,LineNumberTable
-keepattributes *Annotation*
-keepattributes Signature
