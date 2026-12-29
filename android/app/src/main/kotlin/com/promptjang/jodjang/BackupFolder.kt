package com.promptjang.jodjang

import android.content.ContentResolver
import android.net.Uri
import android.provider.DocumentsContract
import android.provider.DocumentsContract.Document
import java.io.IOException
import java.io.OutputStream

/**
 * The folder the user picked for backups the app makes by itself, see
 * auto_backup.dart. Only files with the [id] of this app on this device are
 * ever removed, so that two devices can use the same folder.
 */
class BackupFolder(private val resolver: ContentResolver, private val tree: Uri, private val id: String) {
    private val folder = DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))
    private val own = Regex("$START\\d{4}-\\d{2}-\\d{2}-\\d{6}-${Regex.escape(id)}\\.zip")

    /**
     * Writes a backup made at [time], which is like 2026-12-13-184205. Only
     * once it is whole are older ones removed: those of the same day, and all
     * but the newest [keep].
     */
    fun save(time: String, keep: Int, write: (OutputStream) -> Unit) {
        val name = "$START$time-$id.zip"
        // Left behind if the app was closed in the middle.
        files().filter { it.first.endsWith(PART) && own.matches(it.first.removeSuffix(PART)) }.forEach { delete(it.second) }
        // Under another name until it is whole: half a file would look like a good one.
        val made = create("application/octet-stream", name + PART, write)
        val renamed = try {
            DocumentsContract.renameDocument(resolver, made, name) != null
        } catch (_: Exception) {
            false
        }
        if (!renamed) {
            // Not every place can do that.
            delete(made)
            create("application/zip", name, write)
        }
        // The clock may have been set back, so the new one need not be the last by name.
        val others = files().filter { it.first != name && own.matches(it.first) }.sortedByDescending { it.first }
        val (sameDay, before) = others.partition { it.first.startsWith(START + time.take(DAY)) }
        (sameDay + before.drop(keep - 1)).forEach { delete(it.second) }
    }

    private fun create(type: String, name: String, write: (OutputStream) -> Unit): Uri {
        val made = DocumentsContract.createDocument(resolver, folder, type, name) ?: throw IOException("No file")
        try {
            (resolver.openOutputStream(made, "w") ?: throw IOException("No file")).use(write)
        } catch (e: Exception) {
            delete(made)
            throw e
        }
        return made
    }

    private fun files(): List<Pair<String, Uri>> {
        val children = DocumentsContract.buildChildDocumentsUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))
        val found = mutableListOf<Pair<String, Uri>>()
        val rows = resolver.query(children, arrayOf(Document.COLUMN_DISPLAY_NAME, Document.COLUMN_DOCUMENT_ID), null, null, null)
            ?: throw IOException("No folder")
        rows.use {
            while (it.moveToNext()) {
                val name = it.getString(0) ?: continue
                found += name to DocumentsContract.buildDocumentUriUsingTree(tree, it.getString(1))
            }
        }
        return found
    }

    private fun delete(file: Uri) {
        try {
            DocumentsContract.deleteDocument(resolver, file)
        } catch (_: Exception) {
            // Then there is one more. The new backup is what matters.
        }
    }

    companion object {
        private const val START = "jodjang-auto-"
        private const val PART = ".part"

        /** How much of the time is the day. */
        private const val DAY = 10

        /** What the user knows the folder as. */
        fun name(resolver: ContentResolver, tree: Uri): String? {
            val folder = DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))
            return resolver.query(folder, arrayOf(Document.COLUMN_DISPLAY_NAME), null, null, null)?.use {
                if (it.moveToFirst()) it.getString(0) else null
            }
        }
    }
}
