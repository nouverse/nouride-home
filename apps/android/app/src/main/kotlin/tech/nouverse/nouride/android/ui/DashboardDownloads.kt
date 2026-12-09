package tech.nouverse.nouride.android.ui

import android.Manifest
import android.app.Activity
import android.util.Base64
import android.webkit.CookieManager
import android.webkit.JavascriptInterface
import android.webkit.WebView
import android.widget.Toast
import tech.nouverse.nouride.android.R
import tech.nouverse.nouride.android.download.Downloads
import tech.nouverse.nouride.android.download.DownloadsFolder
import tech.nouverse.nouride.android.download.FileOpened
import tech.nouverse.nouride.android.download.OpenedFiles
import tech.nouverse.nouride.android.server.RemoteHost
import java.io.File
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import kotlin.concurrent.thread

/**
 * The dashboard's downloads, kept in the phone's Downloads with a line that says so (`spec/downloads.md`).
 *
 * The dashboard downloads by clicking a link with a `download` name (`res/raw/dashboard_downloads.js` catches it): a
 * file on Nouride is fetched here with the dashboard's session, from `CookieManager`; a `blob:` the page made is read in
 * the page and handed over in pieces (`Bridge`). A download that reaches the WebView another way (a page the server
 * answers with `attachment`) comes through `setDownloadListener` and goes the same two ways. Only Nouride's own
 * (`Downloads.source`): another machine's address goes to the browser, so the session never leaves for it.
 *
 * A PDF is not kept but shown (`FileOpened`, `spec/file-opened.md`): the WebView draws none, so one the dashboard
 * opens arrives here as a download too, and is handed to the app's own screen for it (`PdfActivity`), which has Save
 * to Downloads in its bar.
 */
internal class DashboardDownloads(
  private val activity: Activity,
  private val web: WebView,
  /** The Nouride the screen shows, asked at each download: the place may change while the screen is open. */
  private val origin: () -> String,
  private val openOutside: (String) -> Unit,
) {
  private val folder = DownloadsFolder(activity)
  private val script: String by lazy { activity.resources.openRawResource(R.raw.dashboard_downloads).bufferedReader().use { it.readText() } }

  /** Blobs being handed over: a file each in the app's cache until the last piece is in. */
  private val incoming = ConcurrentHashMap<String, Incoming>()

  /** A download waiting for Android's storage permission (before Android 10 only). */
  private var waiting: (() -> Unit)? = null

  /** [view]: it is a PDF, shown on the app's own screen once it is whole, not saved. */
  private class Incoming(val name: String, val file: File, val view: Boolean)

  /** The WebView's, read here: a WebView may only be asked on the main thread, and a download runs on its own. */
  private lateinit var userAgent: String

  /** After the WebView's user agent is set. */
  fun attach() {
    userAgent = web.settings.userAgentString
    web.addJavascriptInterface(Bridge(), BRIDGE)
    web.setDownloadListener { url, _, disposition, type, _ -> fromListener(url, disposition, type) }
  }

  /** On every page of the dashboard, as soon as it is there. */
  fun inject() {
    web.evaluateJavascript(script, null)
  }

  /** Android's answer to the storage permission. */
  fun permissionAnswered(granted: Boolean) {
    val next = waiting
    waiting = null
    if (granted) next?.invoke() else say(R.string.download_needs_permission)
  }

  /**
   * A file the WebView will not show itself, handed to its download listener: a page the server answers with
   * `attachment`, and a PDF the dashboard opens, as a WebView draws none. Also called for the hidden WebView a new
   * tab opens in (`DashboardActivity.NewWindows`), which has no listener of its own.
   */
  fun fromListener(url: String, disposition: String?, type: String?) {
    val blob = url.startsWith("blob:", ignoreCase = true)
    when (FileOpened.how(Downloads.source(url, origin()), type, Downloads.name(null, disposition, url))) {
      // A blob is read in the page, which knows its type: whether it is shown is decided as it is handed over.
      FileOpened.How.VIEW, FileOpened.How.SAVE -> when {
        blob -> web.evaluateJavascript("window.__nourideHomeDownloads && window.__nourideHomeDownloads(${quoted(url)}, \"\")", null)
        FileOpened.pdf(type, Downloads.name(null, disposition, url)) -> view(url, null, disposition)
        else -> fetch(url, null, disposition)
      }
      FileOpened.How.OUTSIDE -> openOutside(url)
      FileOpened.How.REFUSED -> Unit
    }
  }

  /** A PDF of this Nouride: read on the app's own screen, which fetches it itself (`PdfActivity`). */
  private fun view(url: String, given: String?, disposition: String?) = activity.runOnUiThread {
    if (!activity.isDestroyed) activity.startActivity(PdfActivity.fetching(activity, url, given, disposition, userAgent))
  }

  /**
   * A file on Nouride, fetched with the dashboard's session and streamed into Downloads; a PDF is shown instead
   * (`FileOpened`), by its name when the page's link gave no type.
   */
  private fun fetch(url: String, given: String?, disposition: String?) {
    when (FileOpened.how(Downloads.source(url, origin()), null, Downloads.name(given, disposition, url))) {
      FileOpened.How.SAVE -> Unit
      FileOpened.How.VIEW -> return view(url, given, disposition)
      FileOpened.How.OUTSIDE -> return activity.runOnUiThread { openOutside(url) }
      FileOpened.How.REFUSED -> return
    }
    askFirst {
      val shown = Downloads.name(given, disposition, url)
      say(R.string.download_started, shown)
      thread(name = "dashboard-download") {
        val saved = try {
          get(url, given, disposition)
        } catch (e: IOException) {
          DownloadsFolder.Saved.Failed
        }
        report(saved, shown)
      }
    }
  }

  private fun get(url: String, given: String?, disposition: String?): DownloadsFolder.Saved {
    // The session's cookie goes with it: never over plain HTTP outside this phone and private networks.
    if (!RemoteHost.opens(url)) return DownloadsFolder.Saved.Failed
    val connection = URL(url).openConnection() as HttpURLConnection
    try {
      connection.connectTimeout = 10_000
      connection.readTimeout = 60_000
      CookieManager.getInstance().getCookie(url)?.let { connection.setRequestProperty("Cookie", it) }
      connection.setRequestProperty("User-Agent", userAgent)
      if (connection.responseCode != HttpURLConnection.HTTP_OK) return DownloadsFolder.Saved.Failed
      val length = connection.getHeaderField("Content-Length")?.toLongOrNull() ?: -1
      if (!folder.fits(length)) return DownloadsFolder.Saved.NoRoom
      val name = Downloads.name(given, connection.getHeaderField("Content-Disposition") ?: disposition, url)
      return connection.inputStream.use { input -> folder.save(name) { out -> input.copyTo(out) } }
    } finally {
      connection.disconnect()
    }
  }

  /** Before Android 10, the storage permission first; then [work], once. */
  private fun askFirst(work: () -> Unit) = activity.runOnUiThread {
    if (!folder.needsPermission()) return@runOnUiThread work()
    waiting = work
    activity.requestPermissions(arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE), PERMISSION_REQUEST)
  }

  private fun report(saved: DownloadsFolder.Saved, shown: String) = when (saved) {
    is DownloadsFolder.Saved.Done -> say(R.string.download_saved, saved.name)
    DownloadsFolder.Saved.NoRoom -> say(R.string.download_no_room, shown)
    DownloadsFolder.Saved.Failed -> say(R.string.download_failed, shown)
  }

  private fun say(text: Int, vararg args: Any) = activity.runOnUiThread {
    if (activity.isDestroyed) return@runOnUiThread
    Toast.makeText(activity, activity.getString(text, *args), Toast.LENGTH_LONG).show()
  }

  /**
   * What the page's script calls, on the WebView's own thread for it. Every page in the WebView could call it, so a
   * blob is taken only when it is the dashboard's own (`Downloads.source`), and nothing is ever read back.
   */
  private inner class Bridge {
    @JavascriptInterface
    fun fetch(url: String, name: String) = this@DashboardDownloads.fetch(url, name, null)

    /** A blob of [size] bytes and of [type] is coming: its id, or "" when it is not taken. */
    @JavascriptInterface
    fun begin(url: String, given: String, size: Double, type: String): String {
      val name = Downloads.name(given, null, url)
      val how = FileOpened.how(Downloads.source(url, origin()), type, name)
      if (how != FileOpened.How.SAVE && how != FileOpened.How.VIEW) return ""
      if (!folder.fits(size.toLong())) {
        say(R.string.download_no_room, name)
        return ""
      }
      val id = UUID.randomUUID().toString()
      val view = how == FileOpened.How.VIEW
      // A file to show is written where its screen keeps it, under its own name; one to save, beside the others.
      val file = if (view) OpenedFiles.place(activity.cacheDir, id, name) else File(File(activity.cacheDir, "downloads").apply { mkdirs() }, id)
      incoming[id] = Incoming(name, file.apply { delete() }, view)
      if (!view) say(R.string.download_started, name)
      return id
    }

    @JavascriptInterface
    fun piece(id: String, base64: String) {
      val each = incoming[id] ?: return
      try {
        each.file.appendBytes(Base64.decode(base64, Base64.DEFAULT))
      } catch (e: Exception) {
        incoming.remove(id)
        each.file.delete()
        report(DownloadsFolder.Saved.Failed, each.name)
      }
    }

    @JavascriptInterface
    fun end(id: String) {
      val each = incoming.remove(id) ?: return
      if (each.view) {
        return activity.runOnUiThread {
          if (activity.isDestroyed) OpenedFiles.remove(activity.cacheDir, each.file) else activity.startActivity(PdfActivity.showing(activity, each.file))
        }
      }
      askFirst {
        thread(name = "dashboard-download") {
          val saved = try {
            each.file.inputStream().use { input -> folder.save(each.name) { out -> input.copyTo(out) } }
          } finally {
            each.file.delete()
          }
          report(saved, each.name)
        }
      }
    }

    @JavascriptInterface
    fun fail(id: String) {
      val each = incoming.remove(id) ?: return
      each.file.delete()
      report(DownloadsFolder.Saved.Failed, each.name)
    }

    /** A blob the page made before this screen could keep it, or let go of already. */
    @JavascriptInterface
    fun unread(given: String) = report(DownloadsFolder.Saved.Failed, Downloads.safe(given))
  }

  private fun quoted(text: String): String = org.json.JSONObject.quote(text)

  companion object {
    const val PERMISSION_REQUEST = 41
    private const val BRIDGE = "NourideHomeDownloads"
  }
}
