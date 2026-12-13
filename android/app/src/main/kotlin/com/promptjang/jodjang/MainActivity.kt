package com.promptjang.jodjang

import android.app.Activity
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import kotlin.concurrent.thread

/** Saves and opens files through Android's file picker. See files.dart. */
class MainActivity : FlutterActivity() {
    private var waiting: MethodChannel.Result? = null
    private var toSave: ByteArray? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "jodjang/files")
            .setMethodCallHandler { call, result ->
                if (waiting != null) {
                    result.error("busy", "A file picker is already open", null)
                    return@setMethodCallHandler
                }
                when (call.method) {
                    "save" -> {
                        toSave = call.argument<ByteArray>("bytes")
                        pick(SAVE, result, Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            type = call.argument<String>("type")
                            putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
                        })
                    }
                    // Not every file manager knows JSON files, so all are shown.
                    "open" -> pick(OPEN, result, Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        type = "*/*"
                    })
                    else -> result.notImplemented()
                }
            }
    }

    private fun pick(request: Int, result: MethodChannel.Result, intent: Intent) {
        waiting = result
        try {
            startActivityForResult(intent.addCategory(Intent.CATEGORY_OPENABLE), request)
        } catch (e: RuntimeException) {
            waiting = null
            toSave = null
            result.error("picker", e.message, null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != SAVE && requestCode != OPEN) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = waiting ?: return
        val bytes = toSave
        waiting = null
        toSave = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(if (requestCode == SAVE) false else null)
            return
        }
        thread {
            try {
                val answer: Any = if (requestCode == SAVE) write(uri, bytes!!) else read(uri)
                runOnUiThread { result.success(answer) }
            } catch (e: Exception) {
                runOnUiThread { result.error("file", e.message, null) }
            }
        }
    }

    private fun write(uri: Uri, bytes: ByteArray): Boolean {
        // "wt" empties a file that is being replaced by a shorter one.
        val out = contentResolver.openOutputStream(uri, "wt") ?: throw IOException("No file")
        out.use { it.write(bytes) }
        return true
    }

    private fun read(uri: Uri): ByteArray {
        val input = contentResolver.openInputStream(uri) ?: throw IOException("No file")
        return input.use { stream ->
            val bytes = stream.readNBytesUpTo(LARGEST + 1)
            if (bytes.size > LARGEST) throw IOException("File is too large")
            bytes
        }
    }

    private fun java.io.InputStream.readNBytesUpTo(most: Int): ByteArray {
        val out = java.io.ByteArrayOutputStream()
        val part = ByteArray(64 * 1024)
        while (out.size() < most) {
            val n = read(part, 0, minOf(part.size, most - out.size()))
            if (n < 0) break
            out.write(part, 0, n)
        }
        return out.toByteArray()
    }

    private companion object {
        const val SAVE = 7001
        const val OPEN = 7002
        const val LARGEST = 64 * 1024 * 1024
    }
}
