package com.promptjang.jodjang

import java.io.File
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import java.util.zip.Deflater
import java.util.zip.ZipEntry
import java.util.zip.ZipInputStream
import java.util.zip.ZipOutputStream

/**
 * A backup is a zip with the data in backup.json and the pictures beside it.
 * Those go from file to file and are never all in memory. Before there were
 * pictures, a backup was only the JSON, and such a file is still read.
 */
object BackupFile {
    private const val DATA = "backup.json"
    private const val PICTURES = "pictures/"

    /** The names the app gives to pictures. Nothing that leads out of a folder. */
    private val picture = Regex("[0-9A-Za-z-]+\\.webp")

    /** There may be pictures missing in [files] when the file was cut off. */
    class Opened(val data: ByteArray, val files: List<String>)

    /** The device is full, and not the file damaged. */
    class NoRoom(cause: IOException) : IOException(cause)

    fun write(to: OutputStream, data: ByteArray, folder: File?, files: List<String>) {
        ZipOutputStream(to.buffered()).use { zip ->
            // The data comes first, so that it is there even when the end is not.
            zip.putNextEntry(ZipEntry(DATA))
            zip.write(data)
            zip.closeEntry()
            // Pictures do not get any smaller.
            zip.setLevel(Deflater.NO_COMPRESSION)
            for (name in files) {
                val file = File(folder ?: break, name)
                if (!file.isFile) continue
                zip.putNextEntry(ZipEntry(PICTURES + name))
                file.inputStream().use { it.copyTo(zip) }
                zip.closeEntry()
            }
        }
    }

    /** Puts the pictures into [to], which is made empty first. Nothing stays there when it fails. */
    fun read(from: InputStream, to: File, largest: Int): Opened {
        to.deleteRecursively()
        try {
            return open(from, to, largest)
        } catch (e: Exception) {
            to.deleteRecursively()
            throw e
        }
    }

    private fun open(from: InputStream, to: File, largest: Int): Opened {
        val input = from.buffered()
        input.mark(2)
        val zipped = input.read() == 'P'.code && input.read() == 'K'.code
        input.reset()
        if (!zipped) return Opened(input.all(largest), emptyList())
        var data: ByteArray? = null
        val files = mutableListOf<String>()
        val zip = ZipInputStream(input)
        try {
            while (true) {
                val entry = zip.nextEntry ?: break
                val name = entry.name.removePrefix(PICTURES)
                if (entry.name == DATA) {
                    data = zip.all(largest)
                } else if (entry.name != name && picture.matches(name)) {
                    extract(zip, File(to, name))
                    files += name
                }
            }
        } catch (e: NoRoom) {
            throw e
        } catch (e: IOException) {
            // Entries without some of their pictures are better than nothing.
            // The app says how many are missing before it replaces anything.
            if (data == null) throw e
        }
        return Opened(data ?: throw IOException("No backup"), files)
    }

    private fun extract(from: InputStream, to: File) {
        val part = File(to.path + ".part")
        try {
            try {
                part.parentFile!!.mkdirs()
                part.createNewFile()
            } catch (e: IOException) {
                throw NoRoom(e)
            }
            part.outputStream().use { out ->
                val buffer = ByteArray(64 * 1024)
                while (true) {
                    val n = from.read(buffer)
                    if (n < 0) break
                    try {
                        out.write(buffer, 0, n)
                    } catch (e: IOException) {
                        throw NoRoom(e)
                    }
                }
            }
            if (!part.renameTo(to)) throw NoRoom(IOException("Not renamed"))
        } finally {
            part.delete()
        }
    }

    private fun InputStream.all(largest: Int): ByteArray {
        val bytes = readUpTo(largest + 1)
        if (bytes.size > largest) throw IOException("File is too large")
        return bytes
    }
}
