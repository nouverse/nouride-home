package tech.nouverse.nouride.android.pdf

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import tech.nouverse.nouride.android.pdf.PdfLayout.Place
import tech.nouverse.nouride.android.pdf.PdfLayout.Size

class PdfLayoutTest {
  /** A 1080 × 2000 screen, three A4 pages (595 × 842 points), a 20 px margin and a 16 px gap. */
  private val a4 = Size(595, 842)
  private val layout = PdfLayout(1080, 2000, listOf(a4, a4, a4), margin = 20, gap = 16)

  /** 1040 wide, so 1040 × 842 / 595 = 1471 tall. */
  private val pageHeight = 1471

  @Test
  fun `pages stand one under another, each as wide as the screen less its margins`() {
    val first = layout.rect(0, 1f)
    assertEquals(20f, first.left)
    assertEquals(20f, first.top)
    assertEquals(1060f, first.right)
    assertEquals((20 + pageHeight).toFloat(), first.bottom)
    assertEquals((20 + pageHeight + 16).toFloat(), layout.rect(1, 1f).top)
    assertEquals(20 + 3 * pageHeight + 2 * 16 + 20, layout.height)
  }

  @Test
  fun `a wide page and a tall page keep their own shapes`() {
    val mixed = PdfLayout(1000, 1000, listOf(Size(200, 100), Size(100, 200)), margin = 0, gap = 0)
    assertEquals(500f, mixed.rect(0, 1f).height)
    assertEquals(2000f, mixed.rect(1, 1f).height)
    assertEquals(500f, mixed.rect(1, 1f).top)
  }

  @Test
  fun `the sheet scrolls to its end and no further, and sideways only when zoomed`() {
    assertEquals(0, layout.maxX(1f))
    assertEquals(layout.height - 2000, layout.maxY(1f))
    assertEquals(1080, layout.maxX(2f))
    assertEquals(Place(1f, 0, 0), layout.held(Place(1f, -50, -50)))
    assertEquals(Place(1f, 0, layout.maxY(1f)), layout.held(Place(1f, 300, 99_999)))
    assertEquals(Place(4f, 0, 0), layout.held(Place(9f, 0, 0)))
    assertEquals(Place(1f, 0, 0), layout.held(Place(0.2f, 0, 0)))
  }

  @Test
  fun `a document shorter than the screen does not scroll`() {
    val short = PdfLayout(1080, 2000, listOf(Size(842, 595)), margin = 20, gap = 16)
    assertEquals(0, short.maxY(1f))
    assertEquals(Place(1f, 0, 0), short.held(Place(1f, 0, 400)))
  }

  @Test
  fun `zooming keeps what is under the fingers under them`() {
    val before = Place(1f, 0, 1000)
    val after = layout.zoomed(before, 2f, focusX = 540f, focusY = 800f)
    assertEquals(2f, after.zoom)
    // The sheet's point under the fingers was (540, 1800); at 2× it is (1080, 3600), still at (540, 800) on screen.
    assertEquals(540, after.x)
    assertEquals(2800, after.y)
    // And back.
    assertEquals(before, layout.zoomed(after, 0.5f, 540f, 800f))
  }

  @Test
  fun `zooming stops at four times and at the whole page, and never leaves the sheet`() {
    assertEquals(4f, layout.zoomed(Place(3f, 0, 0), 3f, 0f, 0f).zoom)
    assertEquals(1f, layout.zoomed(Place(1.5f, 200, 0), 0.1f, 540f, 0f).zoom)
    assertEquals(0, layout.zoomed(Place(1.5f, 200, 0), 0.1f, 540f, 0f).x)
    val end = layout.zoomed(Place(2f, 1080, layout.maxY(2f)), 0.5f, 1080f, 2000f)
    assertEquals(Place(1f, 0, layout.maxY(1f)), end)
  }

  @Test
  fun `only the pages on screen are asked for`() {
    assertEquals(0..1, layout.visible(Place(1f, 0, 0)))
    assertEquals(1..2, layout.visible(Place(1f, 0, 20 + pageHeight + 16)))
    assertEquals(2..2, layout.visible(Place(1f, 0, layout.maxY(1f) + 1500)))
    // Zoomed in, one page fills the screen.
    assertEquals(0..0, layout.visible(Place(4f, 0, 100)))
    assertEquals(IntRange.EMPTY, PdfLayout(1080, 2000, emptyList(), 20, 16).visible(Place(1f, 0, 0)))
  }

  @Test
  fun `in the gap between two pages the page under it is the one shown`() {
    val gapped = PdfLayout(100, 10, listOf(Size(100, 100), Size(100, 100)), margin = 0, gap = 50)
    assertEquals(1..1, gapped.visible(Place(1f, 0, 110)))
  }

  @Test
  fun `a page's picture is as wide as it stands, to twice the screen and eight million pixels`() {
    assertEquals(1040, layout.pictureWidth(0, 1f))
    assertEquals(2080, layout.pictureWidth(0, 2f))
    assertEquals(2160, layout.pictureWidth(0, 4f))
    assertEquals(3055, layout.pictureHeight(0, 2160))
    // A receipt forty times as tall as it is wide: held to the pixel budget, not to the screen.
    val receipt = PdfLayout(1080, 2000, listOf(Size(100, 4000)), margin = 0, gap = 0)
    val width = receipt.pictureWidth(0, 1f)
    assertTrue("$width", width in 440..450)
    assertTrue(width.toLong() * receipt.pictureHeight(0, width) <= PdfLayout.MAX_PIXELS)
  }
}
