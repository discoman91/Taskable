package com.benoit.taskable

import android.content.ContentValues
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.text.format.DateFormat
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "taskable/system")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // Réglages › Langue et région : valeurs de l'appareil.
                    "is24Hour" -> result.success(DateFormat.is24HourFormat(this))
                    "firstDayOfWeek" -> result.success(firstDayOfWeek())
                    // Sauvegarde : fichier dans Téléchargements.
                    "saveToDownloads" -> result.success(
                        saveToDownloads(
                            call.argument<String>("name") ?: "Taskable.bak",
                            call.argument<String>("content") ?: "",
                            call.argument<String>("mime") ?: "application/octet-stream",
                        ),
                    )
                    else -> result.notImplemented()
                }
            }
    }

    /** 1 = lundi … 7 = dimanche (Calendar : 1 = dimanche). */
    private fun firstDayOfWeek(): Int {
        val locale = Locale.getDefault(Locale.Category.FORMAT)
        val first = java.util.Calendar.getInstance(locale).firstDayOfWeek
        return (first + 5) % 7 + 1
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
}
