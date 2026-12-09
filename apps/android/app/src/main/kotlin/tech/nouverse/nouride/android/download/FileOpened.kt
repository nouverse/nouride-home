package tech.nouverse.nouride.android.download

/**
 * Which file the dashboard hands its screen the app shows itself, and which it keeps in Downloads
 * (`spec/file-opened.md`): a PDF of the Nouride the screen shows is read in the app, where Back returns to the
 * dashboard, as the WebView draws none. Pure, so every type and name a server may send is tested without a phone.
 */
object FileOpened {
  enum class How {
    /** A PDF of this Nouride: shown on the app's own screen (`ui/PdfActivity`). */
    VIEW,

    /** Any other file of this Nouride: kept in Downloads. */
    SAVE,

    /** Another machine's: the browser's. */
    OUTSIDE,

    /** Nothing to fetch. */
    REFUSED,
  }

  private const val PDF = "application/pdf"
  private const val PDF_ENDING = ".pdf"

  /** Types a server gives a file it will not name: the file's name says what it is then. */
  private val SAYS_NOTHING = setOf("", "application/octet-stream", "binary/octet-stream", "application/force-download", "application/x-download")

  /** What becomes of a file from [source], handed over as [type] (null when it had none) and named [name]. */
  fun how(source: Downloads.Source, type: String?, name: String): How = when (source) {
    Downloads.Source.OUTSIDE -> How.OUTSIDE
    Downloads.Source.REFUSED -> How.REFUSED
    Downloads.Source.SAVE -> if (pdf(type, name)) How.VIEW else How.SAVE
  }

  /** A type that names something else wins over the name: `report.pdf` sent as `text/html` is not a PDF. */
  fun pdf(type: String?, name: String): Boolean {
    val kind = type.orEmpty().substringBefore(';').trim().lowercase()
    if (kind == PDF) return true
    return kind in SAYS_NOTHING && name.length > PDF_ENDING.length && name.endsWith(PDF_ENDING, ignoreCase = true)
  }
}
