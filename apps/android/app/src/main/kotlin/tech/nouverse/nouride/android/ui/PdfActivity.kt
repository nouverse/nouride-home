package tech.nouverse.nouride.android.ui

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import android.text.TextUtils
import android.view.Gravity
import android.view.View
import android.webkit.CookieManager
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import tech.nouverse.nouride.android.R
import tech.nouverse.nouride.android.download.Downloads
import tech.nouverse.nouride.android.download.DownloadsFolder
import tech.nouverse.nouride.android.download.OpenedFileProvider
import tech.nouverse.nouride.android.download.OpenedFiles
import tech.nouverse.nouride.android.pdf.PdfDocument
import tech.nouverse.nouride.android.server.RemoteHost
import java.io.File
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.util.UUID
import kotlin.concurrent.thread

/**
 * A PDF of the dashboard's, read in the app (`spec/file-opened.md`): the WebView draws none, so the dashboard's screen
 * hands it here (`DashboardDownloads`) instead of leaving it in Downloads for the person to go and find. A screen of
 * its own, as Versions is: its back and the file's name at the top, with Share and Save to Downloads beside them, then
 * the pages one under another (`PdfPagesView`). Back, the bar's or the phone's, closes it, and the dashboard is where
 * it was. Nothing stands over the screen: what went wrong is said in the middle of it (`PdfLook`).
 *
 * The file is fetched with the dashboard's session into the app's cache (`OpenedFiles`), never into Downloads, and
 * removed when the screen closes; Save to Downloads is the dashboard's own download, with its line.
 */
class PdfActivity : Activity() {
  private lateinit var ui: Ui
  private lateinit var title: TextView
  private lateinit var share: View
  private lateinit var save: View
  private lateinit var body: FrameLayout
  private lateinit var message: LinearLayout
  private val folder by lazy { DownloadsFolder(this) }

  /** The file once it is here, and its name: what the bar's two buttons take. */
  private var file: File? = null
  private var name: String = ""
  private var document: PdfDocument? = null

  /** Save to Downloads, waiting for Android's storage permission (before Android 10 only). */
  private var waiting: (() -> Unit)? = null

  /** The screen is gone: what a thread brings back after it is let go, not shown. */
  @Volatile
  private var closed = false

  /** In the appearance chosen on the More tab (`Appearances`). */
  override fun attachBaseContext(base: Context) = super.attachBaseContext(Appearances.wrap(base))

  override fun onCreate(savedInstanceState: Bundle?) {
    super.onCreate(savedInstanceState)
    ui = Ui(this)
    ui.lightSystemBars(window)
    setContentView(views())
    FocusRing.follow(this)
    // The system ended the screen behind another app (a share) and made it again: the file is still in the cache.
    val kept = (savedInstanceState?.getString(STATE_FILE) ?: intent.getStringExtra(EXTRA_FILE))?.let(::File)?.takeIf { it.isFile }
    name = savedInstanceState?.getString(STATE_NAME) ?: intent.getStringExtra(EXTRA_NAME) ?: Downloads.name(intent.getStringExtra(EXTRA_GIVEN), intent.getStringExtra(EXTRA_DISPOSITION), intent.getStringExtra(EXTRA_URL).orEmpty())
    title.text = name
    val cache = cacheDir
    thread(name = "pdf-sweep") { OpenedFiles.sweep(cache, kept) }
    if (kept != null) draw(kept) else fetch()
  }

  private fun views(): View {
    val root = LinearLayout(this).apply {
      orientation = LinearLayout.VERTICAL
      background = ui.page()
    }
    title = ui.text(17f, R.color.ink, bold = true).apply {
      setSingleLine(true)
      // A long name keeps its ending, which says what kind of file it is.
      ellipsize = TextUtils.TruncateAt.MIDDLE
      setPadding(ui.dp(6), 0, ui.dp(6), 0)
    }
    share = barButton(R.drawable.ic_share, R.string.share) { share() }
    save = barButton(R.drawable.ic_save, R.string.pdf_save) { save() }
    root.addView(LinearLayout(this).apply {
      orientation = LinearLayout.HORIZONTAL
      gravity = Gravity.CENTER_VERTICAL
      setPadding(ui.dp(8), ui.dp(8), ui.dp(8), ui.dp(8))
      minimumHeight = ui.dp(56)
      addView(barButton(R.drawable.ic_back, R.string.close) { finish() })
      addView(title, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f))
      addView(share)
      addView(save)
    })
    message = LinearLayout(this).apply {
      orientation = LinearLayout.VERTICAL
      gravity = Gravity.CENTER
      setPadding(ui.dp(32), 0, ui.dp(32), 0)
    }
    body = FrameLayout(this).apply { addView(message) }
    root.addView(body, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f))
    return root
  }

  /** One of the bar's buttons: a picture, its name for a screen reader, and room for a finger or a remote's ring. */
  private fun barButton(icon: Int, words: Int, onClick: () -> Unit): ImageView = ImageView(this).apply {
    setImageResource(icon)
    contentDescription = getString(words)
    setPadding(ui.dp(10), ui.dp(10), ui.dp(10), ui.dp(10))
    isFocusable = true
    setOnClickListener { onClick() }
    layoutParams = LinearLayout.LayoutParams(ui.dp(44), ui.dp(44))
  }

  /** The state's sentence in the middle of the screen, and which of the bar's buttons there are. */
  private fun show(look: PdfLook) {
    share.visibility = if (look.file) View.VISIBLE else View.GONE
    save.visibility = if (look.file) View.VISIBLE else View.GONE
    message.removeAllViews()
    message.visibility = if (look.title == null) View.GONE else View.VISIBLE
    val shown = name.ifEmpty { getString(R.string.pdf_fallback_name) }
    look.title?.let { words -> message.addView(ui.text(18f, R.color.ink, bold = true, center = true).apply { text = getString(words, shown) }, ui.fullWidth()) }
    look.body?.let { words -> message.addView(ui.text(15f, R.color.muted, center = true).apply { setText(words) }, ui.fullWidth(6)) }
    if (look == PdfLook.OPENING) {
      message.addView(ui.progressBar().apply { isIndeterminate = true }, LinearLayout.LayoutParams(ui.dp(160), ui.dp(12)).apply { topMargin = ui.dp(16) })
    }
    if (look.retry) message.addView(ui.primary { fetch() }.apply { setText(R.string.action_retry) }, ui.fullWidth(20))
  }

  /** What a fetch came to. */
  private sealed class Fetched {
    data class Here(val file: File) : Fetched()
    object NoRoom : Fetched()
    object Failed : Fetched()
  }

  /** The file from Nouride into the cache, with the dashboard's session, then its pages. */
  private fun fetch() {
    val url = intent.getStringExtra(EXTRA_URL) ?: return show(PdfLook.FAILED)
    show(PdfLook.OPENING)
    thread(name = "pdf-fetch") {
      val got = try {
        get(url)
      } catch (e: IOException) {
        Fetched.Failed
      }
      runOnUiThread {
        when (got) {
          is Fetched.Here -> if (closed) OpenedFiles.remove(cacheDir, got.file) else draw(got.file)
          Fetched.NoRoom -> if (!closed) show(PdfLook.NO_ROOM)
          Fetched.Failed -> if (!closed) show(PdfLook.FAILED)
        }
      }
    }
  }

  private fun get(url: String): Fetched {
    // The session's cookie goes with it: never over plain HTTP outside this phone and private networks.
    if (!RemoteHost.opens(url)) return Fetched.Failed
    val connection = URL(url).openConnection() as HttpURLConnection
    try {
      connection.connectTimeout = 10_000
      connection.readTimeout = 60_000
      CookieManager.getInstance().getCookie(url)?.let { connection.setRequestProperty("Cookie", it) }
      intent.getStringExtra(EXTRA_USER_AGENT)?.let { connection.setRequestProperty("User-Agent", it) }
      if (connection.responseCode != HttpURLConnection.HTTP_OK) return Fetched.Failed
      val length = connection.getHeaderField("Content-Length")?.toLongOrNull() ?: -1
      if (length + DownloadsFolder.HEADROOM > cacheDir.usableSpace) return Fetched.NoRoom
      val named = Downloads.name(intent.getStringExtra(EXTRA_GIVEN), connection.getHeaderField("Content-Disposition") ?: intent.getStringExtra(EXTRA_DISPOSITION), url)
      val target = OpenedFiles.place(cacheDir, UUID.randomUUID().toString(), named)
      try {
        connection.inputStream.use { input -> target.outputStream().use { input.copyTo(it) } }
      } catch (e: IOException) {
        OpenedFiles.remove(cacheDir, target)
        return if (cacheDir.usableSpace < DownloadsFolder.HEADROOM) Fetched.NoRoom else Fetched.Failed
      }
      return Fetched.Here(target)
    } finally {
      connection.disconnect()
    }
  }

  /** The file is here: its name in the bar, then its pages, or that they cannot be drawn. */
  private fun draw(here: File) {
    file = here
    name = here.name
    title.text = name
    show(PdfLook.OPENING)
    thread(name = "pdf-open") {
      val opened = PdfDocument.open(here)
      runOnUiThread {
        if (closed) return@runOnUiThread opened?.close() ?: Unit
        if (opened == null) return@runOnUiThread show(PdfLook.NOT_DRAWN)
        document = opened
        show(PdfLook.SHOWN)
        val pages = PdfPagesView(this, opened, marginPx = ui.dp(12), gapPx = ui.dp(10))
        body.addView(pages, 0)
        pages.requestFocus()
      }
    }
  }

  /** The file handed to the app the person picks, read only (`OpenedFileProvider`). */
  private fun share() {
    val here = file ?: return
    val address = OpenedFileProvider.uri(this, here)
    val send = Intent(Intent.ACTION_SEND)
      .setType(DownloadsFolder.mimeOf(here.name))
      .putExtra(Intent.EXTRA_STREAM, address)
      .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
    // The chooser reads the address from the clip to show the file and to pass the permission on.
    send.clipData = ClipData.newRawUri(here.name, address)
    try {
      startActivity(Intent.createChooser(send, null).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
    } catch (e: ActivityNotFoundException) {
      Toast.makeText(this, R.string.no_app_for_link, Toast.LENGTH_SHORT).show()
    }
  }

  /** The file kept in the phone's Downloads under its own name, a second copy numbered: the dashboard's download. */
  private fun save() {
    val here = file ?: return
    askFirst {
      say(R.string.download_started, here.name)
      thread(name = "pdf-save") {
        val saved = if (!folder.fits(here.length())) DownloadsFolder.Saved.NoRoom else try {
          here.inputStream().use { input -> folder.save(here.name) { out -> input.copyTo(out) } }
        } catch (e: IOException) {
          DownloadsFolder.Saved.Failed
        }
        when (saved) {
          is DownloadsFolder.Saved.Done -> say(R.string.download_saved, saved.name)
          DownloadsFolder.Saved.NoRoom -> say(R.string.download_no_room, here.name)
          DownloadsFolder.Saved.Failed -> say(R.string.download_failed, here.name)
        }
      }
    }
  }

  /** Before Android 10, the storage permission first; then [work], once. */
  private fun askFirst(work: () -> Unit) {
    if (!folder.needsPermission()) return work()
    waiting = work
    requestPermissions(arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE), PERMISSION_REQUEST)
  }

  override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
    super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    if (requestCode != PERMISSION_REQUEST) return
    val next = waiting
    waiting = null
    if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) next?.invoke() else say(R.string.download_needs_permission)
  }

  private fun say(text: Int, vararg args: Any) = runOnUiThread {
    if (!closed) Toast.makeText(this, getString(text, *args), Toast.LENGTH_LONG).show()
  }

  override fun onSaveInstanceState(outState: Bundle) {
    super.onSaveInstanceState(outState)
    file?.let { outState.putString(STATE_FILE, it.path) }
    outState.putString(STATE_NAME, name)
  }

  override fun onDestroy() {
    closed = true
    document?.close()
    // Closed by the person: the copy goes. Ended by the system behind another app, it is kept for when it comes back.
    if (isFinishing) file?.let { OpenedFiles.remove(cacheDir, it) }
    super.onDestroy()
  }

  companion object {
    private const val EXTRA_URL = "url"
    private const val EXTRA_GIVEN = "given"
    private const val EXTRA_DISPOSITION = "disposition"
    private const val EXTRA_USER_AGENT = "user_agent"
    private const val EXTRA_FILE = "file"
    private const val EXTRA_NAME = "name"
    private const val STATE_FILE = "file"
    private const val STATE_NAME = "name"
    private const val PERMISSION_REQUEST = 42

    /** A file still on Nouride, at [url]: fetched by the screen itself, as the dashboard's session allows. */
    fun fetching(context: Context, url: String, given: String?, disposition: String?, userAgent: String): Intent =
      Intent(context, PdfActivity::class.java)
        .putExtra(EXTRA_URL, url)
        .putExtra(EXTRA_GIVEN, given)
        .putExtra(EXTRA_DISPOSITION, disposition)
        .putExtra(EXTRA_USER_AGENT, userAgent)

    /** A file already in the cache ([OpenedFiles.place]): a `blob:` the dashboard made, handed over in pieces. */
    fun showing(context: Context, file: File): Intent =
      Intent(context, PdfActivity::class.java).putExtra(EXTRA_FILE, file.path).putExtra(EXTRA_NAME, file.name)
  }
}
