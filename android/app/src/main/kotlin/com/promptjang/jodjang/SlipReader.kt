package com.promptjang.jodjang

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ColorMatrix
import android.graphics.ColorMatrixColorFilter
import android.graphics.Paint
import com.googlecode.tesseract.android.TessBaseAPI
import java.io.File
import java.io.IOException
import zxingcpp.BarcodeReader

/**
 * Reads the QR codes and the text on a picture, on this device only. What they
 * mean is worked out in slip_code.dart and slip_text.dart. Not for the main
 * thread.
 */
class SlipReader(private val context: Context) {
    private val barcodes by lazy {
        BarcodeReader(
            BarcodeReader.Options(
                formats = setOf(BarcodeReader.Format.QR_CODE),
                tryHarder = true,
                tryRotate = true,
                tryInvert = true,
                tryDownscale = true,
                // As it is, not made nicer to read.
                textMode = BarcodeReader.TextMode.PLAIN,
            ),
        )
    }

    fun codes(file: File): List<String> = open(file).use { picture ->
        barcodes.read(picture).mapNotNull { it.text }
    }

    /** [way] is a ReadingWay of attachment_files.dart. */
    fun text(file: File, way: String): String {
        val picture = if (way == "contrast") open(file).use(::lighter) else open(file)
        return picture.use { read(it, way) }
    }

    private fun read(picture: Bitmap, way: String): String {
        val models = models()
        // Takes much memory, so it is not kept between two slips.
        val tesseract = TessBaseAPI()
        try {
            if (!tesseract.init(models.path, LANGUAGES.joinToString("+"), TessBaseAPI.OEM_LSTM_ONLY)) {
                throw IOException("The models do not work")
            }
            tesseract.pageSegMode = if (way == "scattered") {
                TessBaseAPI.PageSegMode.PSM_SPARSE_TEXT
            } else {
                TessBaseAPI.PageSegMode.PSM_SINGLE_COLUMN
            }
            tesseract.setImage(picture)
            return tesseract.utF8Text.orEmpty()
        } finally {
            tesseract.recycle()
        }
    }

    /** Without colours, and everything but the dark text nearly white. */
    private fun lighter(picture: Bitmap): Bitmap {
        val out = Bitmap.createBitmap(picture.width, picture.height, Bitmap.Config.ARGB_8888)
        val colours = ColorMatrix().apply {
            setSaturation(0f)
            postConcat(ColorMatrix().apply { setScale(1 / WHITE, 1 / WHITE, 1 / WHITE, 1f) })
        }
        val canvas = Canvas(out)
        // Behind corners that are see-through.
        canvas.drawColor(Color.WHITE)
        canvas.drawBitmap(picture, 0f, 0f, Paint().apply { colorFilter = ColorMatrixColorFilter(colours) })
        return out
    }

    private fun open(file: File): Bitmap = BitmapFactory.decodeFile(file.path) ?: throw IOException("No picture")

    /** Tesseract wants its models as files, in a folder called tessdata. */
    private fun models(): File = synchronized(LANGUAGES) {
        // One at a time, also when Android made the activity anew meanwhile.
        val home = File(context.noBackupFilesDir, "models-$MODELS")
        val folder = File(home, "tessdata")
        folder.mkdirs()
        for (language in LANGUAGES) {
            val model = File(folder, "$language.traineddata")
            if (model.exists()) continue
            // Under another name until it is complete.
            val part = File(folder, "$language.part")
            context.assets.open("tessdata/${model.name}").use { from ->
                part.outputStream().use { from.copyTo(it) }
            }
            if (!part.renameTo(model)) throw IOException("Not written")
        }
        home
    }

    private fun <T> Bitmap.use(then: (Bitmap) -> T): T = try {
        then(this)
    } finally {
        recycle()
    }

    private companion object {
        val LANGUAGES = listOf("tha", "eng")

        /** To be raised when the models change. */
        const val MODELS = 1

        /** What is at least this light becomes white. */
        const val WHITE = 0.7f
    }
}
