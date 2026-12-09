package tech.nouverse.nouride.android.pdf

import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sqrt

/**
 * Where each page of a document stands on the viewer's sheet: the pages one under another, each as wide as the screen
 * less a margin, a gap between them. The sheet is laid out once for a screen's size and then only scaled by the zoom,
 * so a page's place is its place at zoom 1 times the zoom. Pure, in pixels, so the arithmetic of scrolling and of
 * zooming about the fingers is tested without a screen.
 */
class PdfLayout(
  val viewWidth: Int,
  val viewHeight: Int,
  /** Each page's width and height as the document gives them, in points: only their ratio matters here. */
  pages: List<Size>,
  private val margin: Int,
  private val gap: Int,
) {
  data class Size(val width: Int, val height: Int)

  data class Rect(val left: Float, val top: Float, val right: Float, val bottom: Float) {
    val width get() = right - left
    val height get() = bottom - top
  }

  /** Where the sheet is and how large it is drawn. */
  data class Place(val zoom: Float, val x: Int, val y: Int)

  val count = pages.size
  private val pageWidth = max(1, viewWidth - 2 * margin)
  private val heights = IntArray(count) { i -> max(1, (pageWidth.toLong() * max(1, pages[i].height) / max(1, pages[i].width)).toInt()) }
  private val tops = IntArray(count).also { tops ->
    var y = margin
    for (i in 0 until count) {
      tops[i] = y
      y += heights[i] + gap
    }
  }

  /** The sheet's height at zoom 1: the pages, the gaps between them, a margin above and below. */
  val height: Int = if (count == 0) 0 else tops[count - 1] + heights[count - 1] + margin

  /** Page [page] on the sheet at [zoom], before scrolling. */
  fun rect(page: Int, zoom: Float): Rect =
    Rect(margin * zoom, tops[page] * zoom, (margin + pageWidth) * zoom, (tops[page] + heights[page]) * zoom)

  fun maxX(zoom: Float): Int = max(0, (viewWidth * zoom).roundToInt() - viewWidth)

  fun maxY(zoom: Float): Int = max(0, (height * zoom).roundToInt() - viewHeight)

  /** [place] with its zoom between [MIN_ZOOM] and [MAX_ZOOM] and the sheet never scrolled past its edges. */
  fun held(place: Place): Place {
    val zoom = place.zoom.coerceIn(MIN_ZOOM, MAX_ZOOM)
    return Place(zoom, place.x.coerceIn(0, maxX(zoom)), place.y.coerceIn(0, maxY(zoom)))
  }

  /**
   * [place] zoomed by [factor] about the point ([focusX], [focusY]) of the screen, where the fingers are: what was
   * under them stays under them, as far as the sheet's edges allow.
   */
  fun zoomed(place: Place, factor: Float, focusX: Float, focusY: Float): Place {
    val zoom = (place.zoom * factor).coerceIn(MIN_ZOOM, MAX_ZOOM)
    val ratio = zoom / place.zoom
    return held(Place(zoom, ((place.x + focusX) * ratio - focusX).roundToInt(), ((place.y + focusY) * ratio - focusY).roundToInt()))
  }

  /** The pages any part of which is on screen at [place], first to last; empty for a document with no pages. */
  fun visible(place: Place): IntRange {
    if (count == 0) return IntRange.EMPTY
    val (top, bottom) = place.y to place.y + viewHeight
    var first = -1
    var last = -1
    for (i in 0 until count) {
      val page = rect(i, place.zoom)
      if (page.bottom > top && page.top < bottom) {
        if (first == -1) first = i
        last = i
      }
    }
    // Between two pages, in the gap: the page under it.
    if (first == -1) return (0 until count).firstOrNull { rect(it, place.zoom).top >= top }?.let { it..it } ?: (count - 1 until count)
    return first..last
  }

  /**
   * How wide page [page] is drawn into its picture at [zoom]: as wide as it stands on screen, but never more than
   * twice the screen's width nor more than [MAX_PIXELS] in all, so a page at the deepest zoom costs what one at 2×
   * does and is shown a little soft.
   */
  fun pictureWidth(page: Int, zoom: Float): Int {
    val wanted = min((pageWidth * zoom).roundToInt(), 2 * viewWidth)
    val ratio = heights[page].toDouble() / pageWidth
    val fits = sqrt(MAX_PIXELS / ratio).toInt()
    return max(1, min(wanted, fits))
  }

  /** The height of the picture [pictureWidth] wide. */
  fun pictureHeight(page: Int, width: Int): Int = max(1, (width.toLong() * heights[page] / pageWidth).toInt())

  companion object {
    const val MIN_ZOOM = 1f
    const val MAX_ZOOM = 4f

    /** What a double tap zooms to, and back from. */
    const val TAP_ZOOM = 2f

    /** The most one page's picture may hold: 8 million pixels, 32 MB as the screen draws it. */
    const val MAX_PIXELS = 8_000_000.0
  }
}
