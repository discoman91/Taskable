package com.benoit.taskable

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/**
 * « Partager › Taskable » depuis une autre application : l'objet et le texte
 * sont gardés pour Flutter, puis Taskable vient devant, comme par son icône
 * (une seule fenêtre, celle déjà ouverte s'il y en a une).
 */
class ShareActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val intent = intent
        if (savedInstanceState == null && intent?.action == Intent.ACTION_SEND) {
            val subject = intent.getCharSequenceExtra(Intent.EXTRA_SUBJECT)
                ?: intent.getCharSequenceExtra(Intent.EXTRA_TITLE)
            val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)
            SharedInbox.put(subject?.toString(), text?.toString())
            packageManager.getLaunchIntentForPackage(packageName)?.let(::startActivity)
        }
        finish()
    }
}

/** Partage reçu, pas encore lu par Flutter. */
object SharedInbox {
    private var pending: Map<String, String?>? = null

    /** Prévient Flutter déjà lancé (écran partagé : pas de retour au premier plan). */
    var listener: (() -> Unit)? = null

    fun put(subject: String?, text: String?) {
        pending = mapOf("subject" to subject, "text" to text)
        listener?.invoke()
    }

    fun take(): Map<String, String?>? = pending.also { pending = null }
}
