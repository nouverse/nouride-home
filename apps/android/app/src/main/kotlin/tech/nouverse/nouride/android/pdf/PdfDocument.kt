package tech.nouverse.nouride.android.pdf

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import java.io.File
import java.util.concurrent.Executors

/**
 * A PDF opened with Android's own `PdfRenderer`: each page's size, and a page drawn into a picture when the screen
 * asks for it. `PdfRenderer` holds one page open at a time and is not safe across threads, so everything it does runs
 * on one thread of its own, and a picture is handed back on the main thread.
 */
internal class PdfDocument private constructor(
  private val descriptor: ParcelFileDescriptor,
  private val renderer: PdfRenderer,
  val sizes: List<PdfLayout.Size>,
) {
  private val thread = Executors.newSingleThreadExecutor { Thread(it, "pdf-pages").apply { isDaemon = true } }
  private val main = Handler(Looper.getMainLooper())

  @Volatile
  private var closed = false

  /**
   * Page [page] drawn [width] × [height] pixels on white, handed to [done] on the main thread; null when it could not
   * be drawn or there was no memory for it. [wanted] is asked on the page thread right before the work: a page
   * scrolled away meanwhile is not drawn.
   */
  fun draw(page: Int, width: Int, height: Int, wanted: () -> Boolean, done: (Bitmap?) -> Unit) {
    if (closed) return
    thread.execute {
      val picture = if (closed || !wanted()) null else try {
        Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888).also { bitmap ->
          bitmap.eraseColor(Color.WHITE)
          renderer.openPage(page).use { it.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY) }
        }
      } catch (e: Exception) {
        null
      } catch (e: OutOfMemoryError) {
        null
      }
      main.post { if (!closed) done(picture) }
    }
  }

  /** After the last page asked for is done: the renderer and the file are let go on the page thread. */
  fun close() {
    if (closed) return
    closed = true
    thread.execute {
      try {
        renderer.close()
        descriptor.close()
      } catch (e: Exception) {
        // Nothing left to let go of.
      }
    }
    thread.shutdown()
  }

  companion object {
    /**
     * Opens [file], reading every page's size once. Null when Android cannot draw it: it asks for a password, it is
     * damaged, or it is not a PDF after all. Not on the main thread: a long document takes a moment.
     */
    fun open(file: File): PdfDocument? {
      var descriptor: ParcelFileDescriptor? = null
      return try {
        descriptor = ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
        val renderer = PdfRenderer(descriptor)
        val sizes = (0 until renderer.pageCount).map { i -> renderer.openPage(i).use { PdfLayout.Size(it.width, it.height) } }
        if (sizes.isEmpty()) {
          renderer.close()
          descriptor.close()
          null
        } else {
          PdfDocument(descriptor, renderer, sizes)
        }
      } catch (e: Exception) {
        // IOException for what is not a PDF, SecurityException for one that asks for a password.
        try {
          descriptor?.close()
        } catch (ignored: Exception) {
          // Already closed by the renderer.
        }
        null
      }
    }
  }
}
