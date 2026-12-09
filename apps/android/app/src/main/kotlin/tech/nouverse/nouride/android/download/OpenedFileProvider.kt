package tech.nouverse.nouride.android.download

import android.content.ContentProvider
import android.content.ContentValues
import android.content.Context
import android.database.Cursor
import android.database.MatrixCursor
import android.net.Uri
import android.os.ParcelFileDescriptor
import android.provider.OpenableColumns
import java.io.File
import java.io.FileNotFoundException

/**
 * Hands the file on the viewer's screen to the app a person shares it with: read only, that one file, and only to the
 * app the share went to (the provider is not exported; the share grants the address for reading). Android refuses a
 * `file:` address in a share, and the app carries no library that would do this for it.
 */
class OpenedFileProvider : ContentProvider() {
  override fun onCreate(): Boolean = true

  private fun file(uri: Uri): File? = context?.let { OpenedFiles.resolve(it.cacheDir, uri.pathSegments) }

  override fun getType(uri: Uri): String? = file(uri)?.let { DownloadsFolder.mimeOf(it.name) }

  /** The name and the size, which is what an app asks before it takes a file. */
  override fun query(uri: Uri, projection: Array<out String>?, selection: String?, selectionArgs: Array<out String>?, sortOrder: String?): Cursor? {
    val file = file(uri) ?: return null
    val columns = projection?.map { it } ?: listOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE)
    return MatrixCursor(columns.toTypedArray(), 1).apply {
      addRow(columns.map { column ->
        when (column) {
          OpenableColumns.DISPLAY_NAME -> file.name
          OpenableColumns.SIZE -> file.length()
          else -> null
        }
      })
    }
  }

  override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor {
    if (mode != "r") throw SecurityException("read only")
    val file = file(uri) ?: throw FileNotFoundException(uri.toString())
    return ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
  }

  override fun insert(uri: Uri, values: ContentValues?): Uri? = null

  override fun update(uri: Uri, values: ContentValues?, selection: String?, selectionArgs: Array<out String>?): Int = 0

  override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?): Int = 0

  companion object {
    /** The address [file], one `OpenedFiles.place` made, is shared under. */
    fun uri(context: Context, file: File): Uri = Uri.Builder()
      .scheme("content")
      .authority("${context.packageName}.opened")
      .appendPath(file.parentFile?.name.orEmpty())
      .appendPath(file.name)
      .build()
  }
}
