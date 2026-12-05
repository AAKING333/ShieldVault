package com.shieldvault.app

import android.content.ContentProvider
import android.content.ContentValues
import android.database.Cursor
import android.database.MatrixCursor
import android.net.Uri
import android.os.ParcelFileDescriptor
import android.provider.OpenableColumns
import java.io.FileNotFoundException
import java.io.IOException

class ShieldVaultSecureProvider : ContentProvider() {
    override fun onCreate(): Boolean = true

    override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor {
        if (mode != "r") throw FileNotFoundException("Read-only secure documents only")
        val token = uri.lastPathSegment ?: throw FileNotFoundException("Missing document token")
        val entry = SecureShareStore.peek(token) ?: throw FileNotFoundException("Secure document expired")
        val pipe = ParcelFileDescriptor.createPipe()
        Thread({
            try {
                ParcelFileDescriptor.AutoCloseOutputStream(pipe[1]).use { output ->
                    output.write(entry.bytes)
                    output.flush()
                }
            } catch (_: IOException) {
                runCatching { pipe[1].close() }
            }
        }, "shieldvault-secure-share").start()
        return pipe[0]
    }

    override fun query(
        uri: Uri,
        projection: Array<out String>?,
        selection: String?,
        selectionArgs: Array<out String>?,
        sortOrder: String?,
    ): Cursor {
        val token = uri.lastPathSegment ?: throw FileNotFoundException("Missing document token")
        val entry = SecureShareStore.peek(token) ?: throw FileNotFoundException("Secure document expired")
        val columns = projection ?: arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE)
        val cursor = MatrixCursor(columns)
        val values = ArrayList<String>(columns.size)
        for (column in columns) {
            values.add(when (column) {
                OpenableColumns.DISPLAY_NAME -> entry.name
                OpenableColumns.SIZE -> entry.bytes.size.toString()
                else -> ""
            })
        }
        cursor.addRow(values)
        return cursor
    }

    override fun getType(uri: Uri): String? {
        return SecureShareStore.peek(uri.lastPathSegment ?: return null)?.mimeType
    }

    override fun insert(uri: Uri, values: ContentValues?): Uri? = null
    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?): Int = 0
    override fun update(uri: Uri, values: ContentValues?, selection: String?, selectionArgs: Array<out String>?): Int = 0
}
