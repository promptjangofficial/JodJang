package com.promptjang.jodjang

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.DocumentsContract
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.io.OutputStream
import kotlin.concurrent.thread

/**
 * Saves and opens files through Android's file picker, see files.dart, and
 * passes on reminders and the widget's buttons, see reminders.dart and
 * quick_add.dart. The lock is in DeviceLock.kt, pictures are in Attachments.kt.
 */
class MainActivity : FlutterActivity() {
    private var waiting: MethodChannel.Result? = null
    private var toSave: ((OutputStream) -> Unit)? = null
    private var reminders: MethodChannel? = null
    private var asking: MethodChannel.Result? = null
    private var adding: MethodChannel? = null

    /** The button of the widget that was tapped, until the app asks for it. */
    private var toAdd: String? = null
    private val lock = DeviceLock(this)

    /**
     * The pictures of a backup until they are used. Not in the cache: files
     * from there count as cache for Android wherever they are moved.
     */
    private val unpacked by lazy { File(filesDir, "restore") }
    private val attachments = Attachments(this)

    override fun onCreate(savedInstanceState: Bundle?) {
        // Android brings the old intent back when the app is opened again from
        // the list of recent apps. That is no new tap.
        val again = intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        toAdd = when {
            savedInstanceState != null -> savedInstanceState.getString(AddWidget.KIND)
            again -> null
            else -> intent.getStringExtra(AddWidget.KIND)
        }
        attachments.receive(intent, savedInstanceState)
        super.onCreate(savedInstanceState)
        // Left behind if the app was closed in the middle of restoring.
        if (unpacked.exists()) unpacked.deleteRecursively()
    }

    /** Android may start the app again while it asks for the PIN, see DeviceLock.kt. */
    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putString(AddWidget.KIND, toAdd)
        attachments.save(outState)
    }

    override fun onDestroy() {
        attachments.close()
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "jodjang/files")
            .setMethodCallHandler { call, result ->
                // Needs no picker, and may come while one is open.
                if (call.method == "saveInto") {
                    saveInto(call, result)
                    return@setMethodCallHandler
                }
                if (call.method == "releaseFolder") {
                    releaseFolder(Uri.parse(call.argument<String>("uri")))
                    result.success(null)
                    return@setMethodCallHandler
                }
                if (waiting != null) {
                    result.error("busy", "A file picker is already open", null)
                    return@setMethodCallHandler
                }
                when (call.method) {
                    "save" -> {
                        val bytes = call.argument<ByteArray>("bytes")!!
                        val folder = call.argument<String>("folder")?.let(::File)
                        val files = call.argument<List<String>>("files")
                        toSave = { out ->
                            if (files == null) out.write(bytes) else BackupFile.write(out, bytes, folder, files)
                        }
                        pick(SAVE, result, Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            type = call.argument<String>("type")
                            putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
                        })
                    }
                    // Not every file manager knows JSON files, so all are shown.
                    "open" -> pick(OPEN, result, Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        type = "*/*"
                    })
                    "pickFolder" ->
                        pick(FOLDER, result, Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).addFlags(KEEP), openable = false)
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "jodjang/lock").setMethodCallHandler(lock)
        attachments.channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "jodjang/attachments")
        adding = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "jodjang/add").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "take" -> {
                        result.success(toAdd)
                        toAdd = null
                    }
                    "canPlace" -> result.success(AddWidget.canPlace(applicationContext))
                    "count" -> result.success(AddWidget.count(applicationContext))
                    "place" -> {
                        AddWidget.place(applicationContext)
                        result.success(null)
                    }
                    "language" -> {
                        AddWidget.setLanguage(applicationContext, call.argument("code"))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
        reminders = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "jodjang/reminders").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "set" -> {
                        Reminders.set(applicationContext, call.argument("list")!!, call.argument("channel")!!)
                        result.success(null)
                    }
                    "allowed" -> result.success(Reminders.allowed(this@MainActivity))
                    "allow" -> allow(result)
                    "settings" -> {
                        openSettings()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    /** Asks at most once at a time. Android itself stops asking after two refusals. */
    private fun allow(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 33 || Reminders.allowed(this) || asking != null) {
            result.success(Reminders.allowed(this))
            return
        }
        asking = result
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), ASK)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        if (requestCode != ASK) {
            super.onRequestPermissionsResult(requestCode, permissions, grantResults)
            return
        }
        asking?.success(Reminders.allowed(this))
        asking = null
    }

    private fun openSettings() {
        val intent = if (Build.VERSION.SDK_INT >= 26) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null))
        }
        startActivity(intent)
    }

    /** A reminder or the widget was tapped while the app was open. */
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        attachments.receive(intent)
        if (intent.getBooleanExtra(Reminders.OPENED, false)) reminders?.invokeMethod("opened", null)
        // Without a kind, it also forgets a tap that the lock kept waiting.
        toAdd = intent.getStringExtra(AddWidget.KIND)
        if (toAdd != null) adding?.invokeMethod("tapped", null)
    }

    /** Writes a backup into the folder that was picked for it. */
    private fun saveInto(call: MethodCall, result: MethodChannel.Result) {
        val bytes = call.argument<ByteArray>("bytes")!!
        val pictures = call.argument<String>("folder")?.let(::File)
        val files = call.argument<List<String>>("files")!!
        val into = BackupFolder(contentResolver, Uri.parse(call.argument<String>("into")), call.argument<String>("id")!!)
        val time = call.argument<String>("time")!!
        val keep = call.argument<Int>("keep")!!
        thread {
            try {
                into.save(time, keep) { out -> BackupFile.write(out, bytes, pictures, files) }
                runOnUiThread { result.success(null) }
            } catch (e: Exception) {
                runOnUiThread { result.error("file", e.message, null) }
            }
        }
    }

    /** Keeps the right to use the folder after the app is closed. */
    private fun keepFolder(uri: Uri): Map<String, String> {
        contentResolver.takePersistableUriPermission(uri, READ_WRITE)
        val name = try {
            BackupFolder.name(contentResolver, uri)
        } catch (_: Exception) {
            null
        }
        return mapOf("uri" to uri.toString(), "name" to (name ?: ""))
    }

    private fun releaseFolder(uri: Uri) {
        try {
            contentResolver.releasePersistableUriPermission(uri, READ_WRITE)
        } catch (_: SecurityException) {
            // It was gone already.
        }
    }

    private fun pick(request: Int, result: MethodChannel.Result, intent: Intent, openable: Boolean = true) {
        waiting = result
        try {
            startActivityForResult(if (openable) intent.addCategory(Intent.CATEGORY_OPENABLE) else intent, request)
        } catch (e: RuntimeException) {
            waiting = null
            toSave = null
            result.error("picker", e.message, null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (lock.onActivityResult(requestCode, resultCode)) return
        if (attachments.onActivityResult(requestCode, resultCode, data)) return
        if (requestCode != SAVE && requestCode != OPEN && requestCode != FOLDER) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = waiting ?: return
        val save = toSave
        waiting = null
        toSave = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(if (requestCode == SAVE) false else null)
            return
        }
        thread {
            try {
                val answer: Any = when (requestCode) {
                    SAVE -> write(uri, save!!)
                    FOLDER -> keepFolder(uri)
                    else -> read(uri)
                }
                runOnUiThread { result.success(answer) }
            } catch (e: BackupFile.NoRoom) {
                runOnUiThread { result.error("space", e.message, null) }
            } catch (e: Exception) {
                runOnUiThread { result.error("file", e.message, null) }
            }
        }
    }

    private fun write(uri: Uri, save: (OutputStream) -> Unit): Boolean {
        try {
            // "wt" empties a file that is being replaced by a shorter one.
            val out = contentResolver.openOutputStream(uri, "wt") ?: throw IOException("No file")
            out.use(save)
        } catch (e: Exception) {
            // Half a file would look like a good one.
            try {
                DocumentsContract.deleteDocument(contentResolver, uri)
            } catch (_: Exception) {
                // Not every place lets the app delete it.
            }
            throw e
        }
        return true
    }

    /** The data of a backup, and where its pictures are until they are used. */
    private fun read(uri: Uri): Map<String, Any> {
        val input = contentResolver.openInputStream(uri) ?: throw IOException("No file")
        val opened = input.use { BackupFile.read(it, unpacked, LARGEST) }
        return mapOf("data" to opened.data, "folder" to unpacked.path, "files" to opened.files)
    }

    private companion object {
        const val SAVE = 7001
        const val OPEN = 7002
        const val ASK = 7003
        const val FOLDER = 7007
        const val READ_WRITE = Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
        const val KEEP = READ_WRITE or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION
        const val LARGEST = 64 * 1024 * 1024
    }
}
