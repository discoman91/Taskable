package com.benoit.taskable

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import android.util.Log

/**
 * Icône du lanceur assortie à la couleur de l'application.
 *
 * Un alias de MainActivity par couleur (`LauncherOrange`, `LauncherGreen`…,
 * voir AndroidManifest.xml), un seul activé à la fois. Changer d'alias fait
 * redessiner l'icône par le lanceur (délai variable selon le téléphone).
 */
object LauncherIcon {
    /** Couleurs de `AppAccent` (lib/config/accent.dart), dans le même ordre. */
    private val accents = listOf(
        "orange", "green", "blue", "yellow", "red",
        "purple", "pink", "teal", "indigo", "brown",
    )

    private const val DEFAULT = "orange"

    private fun component(context: Context, accent: String) = ComponentName(
        context.packageName,
        "com.benoit.taskable.Launcher" + accent.replaceFirstChar { it.uppercase() },
    )

    private fun isEnabled(context: Context, accent: String): Boolean =
        when (context.packageManager.getComponentEnabledSetting(component(context, accent))) {
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> true
            PackageManager.COMPONENT_ENABLED_STATE_DEFAULT -> accent == DEFAULT
            else -> false
        }

    /**
     * Active l'alias de [accent] et désactive les autres. Vrai si l'icône a
     * changé. Couleur inconnue : l'orange.
     */
    fun apply(context: Context, accent: String): Boolean {
        val target = if (accent in accents) accent else DEFAULT
        val alreadyOnly = accents.all { isEnabled(context, it) == (it == target) }
        if (alreadyOnly) return false
        val pm = context.packageManager
        return try {
            // Le nouvel alias d'abord : l'appli n'est jamais sans icône.
            pm.setComponentEnabledSetting(
                component(context, target),
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                PackageManager.DONT_KILL_APP,
            )
            for (other in accents) {
                if (other == target || !isEnabled(context, other)) continue
                pm.setComponentEnabledSetting(
                    component(context, other),
                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                    PackageManager.DONT_KILL_APP,
                )
            }
            Log.i("Taskable", "Icône du lanceur : $target")
            true
        } catch (e: Exception) {
            Log.w("Taskable", "Icône du lanceur impossible : ${e.message}")
            false
        }
    }
}
