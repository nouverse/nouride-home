package tech.nouverse.nouride.android.ui

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.util.LruCache
import android.view.GestureDetector
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.ScaleGestureDetector
import android.view.View
import android.widget.OverScroller
import java.util.concurrent.ConcurrentHashMap
import tech.nouverse.nouride.android.pdf.PdfDocument
import tech.nouverse.nouride.android.pdf.PdfLayout
import tech.nouverse.nouride.android.pdf.PdfLayout.Place

/**
 * A document's pages, one under another on a sheet a finger scrolls and two fingers zoom (`PdfLayout` is where each
 * page stands). Only the pages on screen are drawn, each into a picture asked of [PdfDocument] and kept while there is
 * room; a page whose picture is not there yet is white paper, and one whose picture was made for another zoom is
 * shown stretched until the new one arrives. A double tap zooms in on the place tapped, and out again. A remote's
 * arrows scroll it.
 */
@SuppressLint("ViewConstructor")
internal class PdfPagesView(context: Context, private val document: PdfDocument, private val marginPx: Int, private val gapPx: Int) : View(context) {
  /** Read on the page thread too, to drop a picture asked for a sheet that is gone. */
  @Volatile
  private var layout: PdfLayout? = null
  private var place = Place(PdfLayout.MIN_ZOOM, 0, 0)
  private val scroller = OverScroller(context)
  private val paper = Paint().apply { color = 0xFFFFFFFF.toInt() }
  private val smooth = Paint(Paint.FILTER_BITMAP_FLAG)
  private val target = RectF()

  /** Each page's picture, by its number: as many as fit in a sixth of the app's memory, the least lately drawn let go first. */
  private val pictures = object : LruCache<Int, Bitmap>((Runtime.getRuntime().maxMemory() / 6).toInt().coerceAtLeast(PICTURES_AT_LEAST)) {
    override fun sizeOf(key: Int, value: Bitmap): Int = value.byteCount
  }

  /** Pages asked of the document and not back yet, with the width asked for. */
  private val asked = ConcurrentHashMap<Int, Int>()

  /** Two fingers are on the screen: pictures for the new zoom are asked once they lift, not at every step between. */
  private var scaling = false

  init {
    isFocusable = true
    isFocusableInTouchMode = true
  }

  private val scale = ScaleGestureDetector(context, object : ScaleGestureDetector.SimpleOnScaleGestureListener() {
    override fun onScaleBegin(detector: ScaleGestureDetector): Boolean {
      scaling = true
      scroller.forceFinished(true)
      return true
    }

    override fun onScale(detector: ScaleGestureDetector): Boolean {
      move { it.zoomed(place, detector.scaleFactor, detector.focusX, detector.focusY) }
      return true
    }

    override fun onScaleEnd(detector: ScaleGestureDetector) {
      scaling = false
      invalidate()
    }
  })

  private val gestures = GestureDetector(context, object : GestureDetector.SimpleOnGestureListener() {
    override fun onDown(e: MotionEvent): Boolean {
      scroller.forceFinished(true)
      return true
    }

    override fun onScroll(e1: MotionEvent?, e2: MotionEvent, distanceX: Float, distanceY: Float): Boolean {
      move { it.held(Place(place.zoom, place.x + distanceX.toInt(), place.y + distanceY.toInt())) }
      return true
    }

    override fun onFling(e1: MotionEvent?, e2: MotionEvent, velocityX: Float, velocityY: Float): Boolean {
      val sheet = layout ?: return false
      scroller.fling(place.x, place.y, -velocityX.toInt(), -velocityY.toInt(), 0, sheet.maxX(place.zoom), 0, sheet.maxY(place.zoom))
      postInvalidateOnAnimation()
      return true
    }

    override fun onDoubleTap(e: MotionEvent): Boolean {
      val to = if (place.zoom > PdfLayout.MIN_ZOOM) PdfLayout.MIN_ZOOM else PdfLayout.TAP_ZOOM
      move { it.zoomed(place, to / place.zoom, e.x, e.y) }
      return true
    }
  })

  private fun move(next: (PdfLayout) -> Place) {
    val sheet = layout ?: return
    place = next(sheet)
    invalidate()
  }

  override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) {
    super.onSizeChanged(w, h, oldw, oldh)
    if (w <= 0 || h <= 0) return
    // The phone turned: the same document on a sheet of another width, from the page that was on top.
    val top = layout?.visible(place)?.first ?: 0
    val sheet = PdfLayout(w, h, document.sizes, marginPx, gapPx)
    layout = sheet
    pictures.evictAll()
    asked.clear()
    place = sheet.held(Place(PdfLayout.MIN_ZOOM, 0, (sheet.rect(top.coerceIn(0, sheet.count - 1), PdfLayout.MIN_ZOOM).top - marginPx).toInt()))
  }

  @SuppressLint("ClickableViewAccessibility")
  override fun onTouchEvent(event: MotionEvent): Boolean {
    scale.onTouchEvent(event)
    if (!scale.isInProgress) gestures.onTouchEvent(event)
    return true
  }

  override fun computeScroll() {
    val sheet = layout ?: return
    if (!scroller.computeScrollOffset()) return
    place = sheet.held(Place(place.zoom, scroller.currX, scroller.currY))
    postInvalidateOnAnimation()
  }

  /** A remote's arrows, or a keyboard's: most of a screen up or down, a third of one sideways when zoomed in. */
  override fun onKeyDown(keyCode: Int, event: KeyEvent): Boolean {
    val sheet = layout ?: return super.onKeyDown(keyCode, event)
    val (dx, dy) = when (keyCode) {
      KeyEvent.KEYCODE_DPAD_DOWN, KeyEvent.KEYCODE_PAGE_DOWN -> 0 to height * 4 / 5
      KeyEvent.KEYCODE_DPAD_UP, KeyEvent.KEYCODE_PAGE_UP -> 0 to -height * 4 / 5
      KeyEvent.KEYCODE_DPAD_RIGHT -> width / 3 to 0
      KeyEvent.KEYCODE_DPAD_LEFT -> -width / 3 to 0
      else -> return super.onKeyDown(keyCode, event)
    }
    val next = sheet.held(Place(place.zoom, place.x + dx, place.y + dy))
    // At the sheet's edge the arrow is the screen's again: up from the first page reaches the bar above.
    if (next == place) return super.onKeyDown(keyCode, event)
    scroller.forceFinished(true)
    scroller.startScroll(place.x, place.y, next.x - place.x, next.y - place.y)
    postInvalidateOnAnimation()
    return true
  }

  override fun onDraw(canvas: Canvas) {
    val sheet = layout ?: return
    val shown = sheet.visible(place)
    for (page in shown) {
      val at = sheet.rect(page, place.zoom)
      target.set(at.left - place.x, at.top - place.y, at.right - place.x, at.bottom - place.y)
      canvas.drawRect(target, paper)
      val picture = pictures.get(page)
      if (picture != null) canvas.drawBitmap(picture, null, target, smooth)
      val width = sheet.pictureWidth(page, place.zoom)
      if (!scaling && (picture == null || picture.width != width)) ask(sheet, page, width)
    }
  }

  private fun ask(sheet: PdfLayout, page: Int, width: Int) {
    if (asked[page] == width) return
    asked[page] = width
    document.draw(page, width, sheet.pictureHeight(page, width), wanted = { asked[page] == width && layout === sheet }) { picture ->
      if (asked[page] == width) asked.remove(page)
      if (picture != null && layout === sheet) {
        pictures.put(page, picture)
        invalidate()
      }
    }
  }

  companion object {
    /** Room for one page's picture at the least, however little memory the app is given. */
    private const val PICTURES_AT_LEAST = 36 * 1024 * 1024
  }
}
