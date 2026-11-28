# Reglas de R8 para el build de release de Quick Message.
# Las librerías de Firebase, Google Maps y Navigation SDK ya traen sus propias
# reglas (consumer rules); aquí solo va lo que el proyecto necesita además.

# --- Flutter ---
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.embedding.** { *; }
-keep class io.flutter.plugins.** { *; }

# Flutter referencia Play Core (componentes diferidos) aunque la app no lo usa.
-dontwarn com.google.android.play.core.**

# --- Canal nativo propio (firma del APK para Maps Web Services) ---
-keep class com.burojuridico.quickmessage.MainActivity { *; }

# --- Google Maps / Navigation SDK ---
-keep class com.google.android.libraries.navigation.** { *; }
-keep class com.google.android.libraries.mapsplatform.** { *; }
-dontwarn com.google.android.libraries.navigation.**

# --- Firebase / Crashlytics: conservar nombres de línea para trazas legibles ---
-keepattributes SourceFile,LineNumberTable,*Annotation*,Signature,InnerClasses,EnclosingMethod
-keep public class * extends java.lang.Exception
