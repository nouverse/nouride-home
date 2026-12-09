package tech.nouverse.nouride.android.ui

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import tech.nouverse.nouride.android.R

class PdfLookTest {
  @Test
  fun `every state but the pages themselves has its sentence`() {
    for (look in PdfLook.values()) {
      if (look == PdfLook.SHOWN) assertNull(look.title) else assertTrue(look.name, look.title != null)
    }
    assertEquals(R.string.pdf_opening, PdfLook.OPENING.title)
    assertEquals(R.string.pdf_failed_title, PdfLook.FAILED.title)
    assertEquals(R.string.pdf_not_drawn_title, PdfLook.NOT_DRAWN.title)
    assertEquals(R.string.download_no_room, PdfLook.NO_ROOM.title)
  }

  @Test
  fun `Share and Save to Downloads are there only once the file is`() {
    assertTrue(PdfLook.SHOWN.file)
    // A file Android cannot draw can still be kept, or opened by another app.
    assertTrue(PdfLook.NOT_DRAWN.file)
    assertFalse(PdfLook.OPENING.file)
    assertFalse(PdfLook.FAILED.file)
    assertFalse(PdfLook.NO_ROOM.file)
  }

  @Test
  fun `Try again is offered for what trying again can fix`() {
    assertTrue(PdfLook.FAILED.retry)
    assertTrue(PdfLook.NO_ROOM.retry)
    assertFalse(PdfLook.NOT_DRAWN.retry)
    assertFalse(PdfLook.OPENING.retry)
    assertFalse(PdfLook.SHOWN.retry)
  }

  /** A screen of its own, never over the dashboard as a dialog, and not opened by any other app. */
  @Test
  fun `the viewer is declared as a screen of the app's own, and its file is shared read only`() {
    val manifest = listOf(File("src/main/AndroidManifest.xml"), File("app/src/main/AndroidManifest.xml")).first { it.exists() }.readText()
    val screen = Regex("""<activity\s[^>]*android:name="\.ui\.PdfActivity"[^>]*>""").find(manifest)?.value
    assertTrue(manifest, screen != null && screen.contains("""android:exported="false""""))
    val provider = Regex("""<provider\s[^>]*android:name="\.download\.OpenedFileProvider"[^>]*>""").find(manifest)?.value
    assertTrue(manifest, provider != null)
    assertTrue(provider!!, provider.contains("""android:exported="false"""") && provider.contains("""android:grantUriPermissions="true""""))
    val source = listOf(File("src/main/kotlin"), File("app/src/main/kotlin")).first { it.isDirectory }.walk().first { it.name == "OpenedFileProvider.kt" }.readText()
    assertTrue(source.contains("""if (mode != "r") throw SecurityException("read only")"""))
  }
}
