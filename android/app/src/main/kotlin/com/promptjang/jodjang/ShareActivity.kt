package com.promptjang.jodjang

import android.app.Activity
import android.content.ClipData
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Bundle
import android.os.Process

/**
 * Where other apps share pictures to. It shows nothing and passes them on to
 * the app, because Android would start a second copy of the app inside the
 * other one. See Attachments.kt.
 */
class ShareActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val uris = try {
            shared(intent)
        } catch (_: RuntimeException) {
            // Anyone can send anything.
            emptyList()
        }
        if (!open(uris)) {
            // One that may not be read would keep the others from coming too.
            open(uris.filter { checkUriPermission(it, Process.myPid(), Process.myUid(), READ) == GRANTED }) || open(emptyList())
        }
        finish()
    }

    private fun open(uris: List<Uri>): Boolean {
        // As the launcher does it, so that both find the same app.
        val open = Intent.makeMainActivity(ComponentName(this, MainActivity::class.java)).addFlags(
            Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_SINGLE_TOP or READ,
        )
        if (uris.isNotEmpty()) {
            open.putParcelableArrayListExtra(Attachments.SLIPS, ArrayList(uris))
            // Passes on the right to read them.
            open.clipData = ClipData.newRawUri(null, uris.first()).apply {
                uris.drop(1).forEach { addItem(ClipData.Item(it)) }
            }
        }
        return try {
            startActivity(open)
            true
        } catch (_: RuntimeException) {
            false
        }
    }

    @Suppress("DEPRECATION")
    private fun shared(intent: Intent): List<Uri> {
        val extras = when (intent.action) {
            Intent.ACTION_SEND -> listOfNotNull(intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM))
            Intent.ACTION_SEND_MULTIPLE -> intent.extras?.uris(Intent.EXTRA_STREAM).orEmpty()
            else -> emptyList()
        }
        val clip = intent.clipData
        return extras.ifEmpty {
            (0 until (clip?.itemCount ?: 0)).mapNotNull { clip!!.getItemAt(it).uri }
        }.distinct().filter {
            // Nothing but what another app has: the rest could be files of this one.
            it.scheme == "content" &&
                packageManager.resolveContentProvider(it.authority.orEmpty(), 0)?.packageName != packageName
        }
    }

    private companion object {
        const val READ = Intent.FLAG_GRANT_READ_URI_PERMISSION
        const val GRANTED = PackageManager.PERMISSION_GRANTED
    }
}
