package com.promptjang.jodjang

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageDecoder
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayInputStream
import java.io.File
import java.io.IOException
import java.nio.ByteBuffer
import java.security.MessageDigest
import java.util.UUID
import kotlin.concurrent.thread
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Lets the user pick pictures and keeps a smaller copy of each in the app's
 * own storage. Android shows the pictures itself, so the app needs no
 * permission and sees only those that were picked. See attachment_files.dart.
 */
class Attachments(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private var waiting: MethodChannel.Result? = null
    private var reading = false
    private var folder: File? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val folder = File(activity.filesDir, call.argument<String>("folder")!!)
        when (call.method) {
            "folder" -> result.success(folder.path)
            "pick" -> pick(folder, result)
            else -> result.notImplemented()
        }
    }

    private fun pick(to: File, result: MethodChannel.Result) {
        if (waiting != null || reading) return result.error("busy", "The pictures are already open", null)
        waiting = result
        folder = to
        // Not every device with Android 13 has the new picker.
        for (intent in listOfNotNull(photos(), files())) {
            try {
                return activity.startActivityForResult(intent, REQUEST)
            } catch (_: RuntimeException) {
                continue
            }
        }
        waiting = null
        result.error("picker", "Nothing here can show pictures", null)
    }

    private fun photos(): Intent? = if (Build.VERSION.SDK_INT < 33) {
        null
    } else {
        Intent(MediaStore.ACTION_PICK_IMAGES)
            .setType("image/*")
            .putExtra(MediaStore.EXTRA_PICK_IMAGES_MAX, min(MOST, MediaStore.getPickImagesMaxLimit()))
    }

    private fun files(): Intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
        .addCategory(Intent.CATEGORY_OPENABLE)
        .setType("image/*")
        .putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)

    /** True when the result was for this. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST) return false
        val result = waiting ?: return true
        val to = folder!!
        waiting = null
        val clip = data?.clipData
        val picked = when {
            resultCode != Activity.RESULT_OK -> emptyList()
            clip != null -> (0 until clip.itemCount).mapNotNull { clip.getItemAt(it).uri }
            else -> listOfNotNull(data?.data)
        }
        // One after another: a large photo takes a lot of memory.
        reading = true
        thread {
            val kept = picked.map { uri ->
                try {
                    keep(uri, to)
                } catch (_: Exception) {
                    null
                } catch (_: OutOfMemoryError) {
                    null
                }
            }
            activity.runOnUiThread {
                reading = false
                if (!activity.isDestroyed) result.success(kept)
            }
        }
        return true
    }

    private fun keep(uri: Uri, folder: File): Map<String, String> {
        val input = activity.contentResolver.openInputStream(uri) ?: throw IOException("No picture")
        val bytes = input.use { it.readUpTo(LARGEST + 1) }
        if (bytes.size > LARGEST) throw IOException("The picture is too large")
        val picture = read(bytes)
        folder.mkdirs()
        val name = "${UUID.randomUUID()}.webp"
        // Under another name until it is complete.
        val part = File(folder, "$name.part")
        try {
            part.outputStream().use { out ->
                @Suppress("DEPRECATION")
                val webp = if (Build.VERSION.SDK_INT >= 30) {
                    Bitmap.CompressFormat.WEBP_LOSSY
                } else {
                    Bitmap.CompressFormat.WEBP
                }
                if (!picture.compress(webp, QUALITY, out)) throw IOException("Not written")
            }
            if (!part.renameTo(File(folder, name))) throw IOException("Not written")
        } finally {
            picture.recycle()
            part.delete()
        }
        val hash = MessageDigest.getInstance("SHA-256").digest(bytes)
        return mapOf("file" to name, "hash" to hash.joinToString("") { "%02x".format(it) })
    }

    /** The picture the right way up, no larger than needed to read a slip. */
    private fun read(bytes: ByteArray): Bitmap {
        if (Build.VERSION.SDK_INT >= 28) {
            return ImageDecoder.decodeBitmap(ImageDecoder.createSource(ByteBuffer.wrap(bytes))) { decoder, info, _ ->
                val scale = scale(info.size.width, info.size.height)
                decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
                decoder.setTargetSize(
                    max(1, (info.size.width * scale).roundToInt()),
                    max(1, (info.size.height * scale).roundToInt()),
                )
            }
        }
        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
        if (options.outWidth <= 0 || options.outHeight <= 0) throw IOException("No picture")
        val scale = scale(options.outWidth, options.outHeight)
        options.inJustDecodeBounds = false
        options.inSampleSize = max(1, (1 / scale).toInt())
        val whole = BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options) ?: throw IOException("No picture")
        val rest = scale(whole.width, whole.height)
        val turn = Matrix().apply {
            postScale(rest, rest)
            val way = orientation(bytes)
            when (way) {
                ExifInterface.ORIENTATION_ROTATE_90, ExifInterface.ORIENTATION_TRANSPOSE -> postRotate(90f)
                ExifInterface.ORIENTATION_ROTATE_180, ExifInterface.ORIENTATION_FLIP_VERTICAL -> postRotate(180f)
                ExifInterface.ORIENTATION_ROTATE_270, ExifInterface.ORIENTATION_TRANSVERSE -> postRotate(270f)
            }
            when (way) {
                ExifInterface.ORIENTATION_FLIP_HORIZONTAL,
                ExifInterface.ORIENTATION_FLIP_VERTICAL,
                ExifInterface.ORIENTATION_TRANSPOSE,
                ExifInterface.ORIENTATION_TRANSVERSE,
                -> postScale(-1f, 1f)
            }
        }
        var right: Bitmap? = null
        try {
            right = Bitmap.createBitmap(whole, 0, 0, whole.width, whole.height, turn, true)
            return right
        } finally {
            if (right !== whole) whole.recycle()
        }
    }

    /** Which way up it was taken. A picture that does not say is as it should be. */
    private fun orientation(bytes: ByteArray): Int = try {
        ExifInterface(ByteArrayInputStream(bytes))
            .getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)
    } catch (_: Exception) {
        ExifInterface.ORIENTATION_NORMAL
    }

    private fun scale(width: Int, height: Int): Float =
        min(1f, min(SHORT / min(width, height), LONG / max(width, height)))

    private companion object {
        const val REQUEST = 7005

        /** How many pictures the picker of Android lets through at once. */
        const val MOST = 10
        const val LARGEST = 32 * 1024 * 1024
        const val QUALITY = 80

        /** The most pixels along each side. A long receipt may be long. */
        const val SHORT = 1280f
        const val LONG = 6000f
    }
}

/** At most [most] bytes, however many there are. */
internal fun java.io.InputStream.readUpTo(most: Int): ByteArray {
    val out = java.io.ByteArrayOutputStream()
    val part = ByteArray(64 * 1024)
    while (out.size() < most) {
        val n = read(part, 0, minOf(part.size, most - out.size()))
        if (n < 0) break
        out.write(part, 0, n)
    }
    return out.toByteArray()
}
