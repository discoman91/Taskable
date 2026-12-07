package com.benoit.taskable

import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.app.Activity
import android.content.Intent
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.speech.RecognizerIntent
import android.text.format.DateFormat
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    /** Couleur d'icône à appliquer au passage en arrière-plan, ou null. */
    private var pendingLauncherIcon: String? = null

    /** Dictée en cours : réponse attendue par Flutter. */
    private var dictation: MethodChannel.Result? = null

    /** Demande de reconnaissance vocale libre, dans la langue [language] (« fr-FR »). */
    private fun speechIntent(language: String?) =
        Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(
                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM,
            )
            if (language != null) putExtra(RecognizerIntent.EXTRA_LANGUAGE, language)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
        }

    @Deprecated("Remplacé par Activity Result API, absente de FlutterActivity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != REQUEST_DICTATION) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val text = if (resultCode == Activity.RESULT_OK) {
            data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull()
        } else {
            null
        }
        dictation?.success(text)
        dictation = null
    }

    override fun onDestroy() {
        SharedInbox.listener = null
        super.onDestroy()
    }

    override fun onStop() {
        super.onStop()
        val accent = pendingLauncherIcon ?: return
        pendingLauncherIcon = null
        LauncherIcon.apply(this, accent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "taskable/system")
        SharedInbox.listener = { channel.invokeMethod("shared", null) }
        channel
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // Réglages › Langue et région : valeurs de l'appareil.
                    "is24Hour" -> result.success(DateFormat.is24HourFormat(this))
                    // Sauvegarde : fichier dans Téléchargements.
                    "saveToDownloads" -> result.success(
                        saveToDownloads(
                            call.argument<String>("name") ?: "Taskable.bak",
                            call.argument<String>("content") ?: "",
                            call.argument<String>("mime") ?: "application/octet-stream",
                        ),
                    )
                    // Icône du lanceur assortie à la couleur (LauncherIcon.kt) :
                    // changée quand l'appli passe en arrière-plan, pour ne pas
                    // faire clignoter le lanceur ni fermer l'appli en cours.
                    "setAppIcon" -> {
                        pendingLauncherIcon = call.argument<String>("accent")
                        result.success(null)
                    }
                    // Synchro inter-applications : nouveau rappel dans Snoozable.
                    "createSnoozableReminder" -> result.success(
                        createSnoozableReminder(
                            call.argument<String>("title") ?: "",
                            call.argument<String>("taskId").orEmpty(),
                        ),
                    )
                    "canDictate" -> result.success(
                        speechIntent(null).resolveActivity(packageManager) != null
                    )
                    "dictate" -> {
                        dictation?.success(null)
                        dictation = result
                        try {
                            @Suppress("DEPRECATION")
                            startActivityForResult(
                                speechIntent(call.argument<String>("language")),
                                REQUEST_DICTATION,
                            )
                        } catch (e: Exception) {
                            dictation = null
                            result.error("DICTATE", e.message, null)
                        }
                    }
                    // « Partager › Taskable » (ShareActivity), lu une fois.
                    "takeShared" -> result.success(SharedInbox.take())
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * Ouvre Snoozable comme son raccourci « Ajouter un rappel », titre en plus
     * (voir MainActivity.kt de Snoozable). Faux si Snoozable est absent.
     */
    private fun createSnoozableReminder(title: String, taskId: String): Boolean =
        try {
            startActivity(
                Intent("com.benoit.snoozable.NEW_REMINDER")
                    .setClassName("com.benoit.snoozable", "com.benoit.snoozable.MainActivity")
                    .putExtra("title", title)
                    .putExtra("taskId", taskId)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK),
            )
            true
        } catch (e: ActivityNotFoundException) {
            false
        } catch (e: SecurityException) {
            Log.w("Taskable", "Ouverture de Snoozable refusée", e)
            false
        }

    /** Sans autorisation : MediaStore dès Android 10, sinon dossier de l'appli. */
    private fun saveToDownloads(name: String, content: String, mime: String): Map<String, String>? =
        try {
            val bytes = content.toByteArray(Charsets.UTF_8)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val values = ContentValues().apply {
                    put(MediaStore.MediaColumns.DISPLAY_NAME, name)
                    put(MediaStore.MediaColumns.MIME_TYPE, mime)
                    put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
                }
                val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)!!
                contentResolver.openOutputStream(uri)!!.use { it.write(bytes) }
                mapOf("label" to "Download/$name", "uri" to uri.toString())
            } else {
                val file = File(getExternalFilesDir(null) ?: filesDir, name)
                file.writeBytes(bytes)
                mapOf("label" to file.path, "uri" to "")
            }
        } catch (e: Exception) {
            Log.e("Taskable", "Enregistrement impossible", e)
            null
        }

    private companion object {
        const val REQUEST_DICTATION = 4711
    }
}
