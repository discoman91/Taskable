# Règles R8 de la version publiée (release.ps1). Sans elles, des classes
# appelées par réflexion ou depuis le manifeste peuvent être retirées et
# l'appli planter en release seulement.

# Code de l'application (récepteurs, services, widgets, canaux Flutter).
-keep class com.benoit.taskable.** { *; }

# flutter_local_notifications : notifications programmées enregistrées
# avec Gson (TypeToken lus par réflexion).
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.reflect.TypeToken
-keep class * extends com.google.gson.reflect.TypeToken
-keep public class * implements java.lang.reflect.Type

# Connexion Google (google_sign_in, Credential Manager).
-keep class com.google.android.gms.auth.** { *; }
-keep class androidx.credentials.** { *; }

# Flutter : composants différés du Play Store non utilisés.
-dontwarn com.google.android.play.core.**
