package tech.nouverse.nouride.android.ui

import tech.nouverse.nouride.android.R

/**
 * What the viewer's screen (`PdfActivity`) says and offers in each state, so no state ships without its words. Pure.
 */
internal enum class PdfLook(
  /** The sentence in the middle of the screen, with the file's name where it has `%1$s`; null while pages are shown. */
  val title: Int?,
  val body: Int?,
  /** Try again, under the sentence. */
  val retry: Boolean,
  /** Share and Save to Downloads in the bar: only once the file is here. */
  val file: Boolean,
) {
  /** On its way from Nouride. */
  OPENING(R.string.pdf_opening, null, retry = false, file = false),

  /** Its pages are on screen. */
  SHOWN(null, null, retry = false, file = true),

  /** Here, but Android cannot draw it: it asks for a password, or is not a PDF after all. It can still be kept. */
  NOT_DRAWN(R.string.pdf_not_drawn_title, R.string.pdf_not_drawn_body, retry = false, file = true),

  /** It did not arrive. */
  FAILED(R.string.pdf_failed_title, R.string.pdf_failed_body, retry = true, file = false),

  /** The phone is full. */
  NO_ROOM(R.string.download_no_room, null, retry = true, file = false),
}
