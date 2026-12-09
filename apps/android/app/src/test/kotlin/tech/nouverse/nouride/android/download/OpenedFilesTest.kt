package tech.nouverse.nouride.android.download

import java.io.File
import java.nio.file.Files
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class OpenedFilesTest {
  private val cache: File = Files.createTempDirectory("opened-files").toFile()
  private val id = "0f8fad5b-d9cb-469f-a165-70867728950e"
  private val other = "7c9e6679-7425-40de-944b-e07fc1f90ae7"

  private fun opened(id: String, name: String): File = OpenedFiles.place(cache, id, name).apply { writeText("%PDF-1.7") }

  @Test
  fun `a file is kept in a folder of its own in the cache, under its own name`() {
    val file = opened(id, "report.pdf")
    assertEquals(File(cache, "opened/$id/report.pdf"), file)
    assertTrue(file.isFile)
  }

  @Test
  fun `a share's address names that one file and nothing else`() {
    val file = opened(id, "report.pdf")
    assertEquals(file, OpenedFiles.resolve(cache, listOf(id, "report.pdf")))
    // Another name, another opening, another shape.
    assertNull(OpenedFiles.resolve(cache, listOf(id, "other.pdf")))
    assertNull(OpenedFiles.resolve(cache, listOf(other, "report.pdf")))
    assertNull(OpenedFiles.resolve(cache, listOf(id)))
    assertNull(OpenedFiles.resolve(cache, listOf(id, "report.pdf", "x")))
    assertNull(OpenedFiles.resolve(cache, emptyList()))
  }

  @Test
  fun `an address never climbs out of the opening's folder`() {
    opened(id, "report.pdf")
    File(cache, "secret.txt").writeText("the session")
    File(cache, "opened/loose.pdf").writeText("x")
    assertNull(OpenedFiles.resolve(cache, listOf(id, "../../secret.txt")))
    assertNull(OpenedFiles.resolve(cache, listOf(id, "..")))
    assertNull(OpenedFiles.resolve(cache, listOf("..", "secret.txt")))
    assertNull(OpenedFiles.resolve(cache, listOf(".", "loose.pdf")))
    assertNull(OpenedFiles.resolve(cache, listOf("opened", "loose.pdf")))
    assertNull(OpenedFiles.resolve(cache, listOf(id, "sub/report.pdf")))
    // A folder is not a file.
    assertNull(OpenedFiles.resolve(cache, listOf(id, "")))
  }

  @Test
  fun `a name that is a link to a file outside the folder is not handed over`() {
    opened(id, "report.pdf")
    val secret = File(cache, "secret.txt").apply { writeText("the session") }
    Files.createSymbolicLink(File(cache, "opened/$id/link.pdf").toPath(), secret.toPath())
    assertNull(OpenedFiles.resolve(cache, listOf(id, "link.pdf")))
  }

  @Test
  fun `closing the screen removes its copy and leaves the others`() {
    val mine = opened(id, "report.pdf")
    val theirs = opened(other, "notes.pdf")
    OpenedFiles.remove(cache, mine)
    assertFalse(mine.exists())
    assertFalse(mine.parentFile!!.exists())
    assertTrue(theirs.isFile)
  }

  @Test
  fun `remove never deletes outside the cache's own folder`() {
    val loose = File(cache, "elsewhere/keep.pdf").apply { parentFile!!.mkdirs(); writeText("x") }
    OpenedFiles.remove(cache, loose)
    assertTrue(loose.isFile)
  }

  @Test
  fun `the next opening sweeps what an ended screen left behind, and keeps its own`() {
    val left = opened(other, "old.pdf")
    val mine = opened(id, "report.pdf")
    OpenedFiles.sweep(cache, mine)
    assertFalse(left.exists())
    assertTrue(mine.isFile)
    OpenedFiles.sweep(cache, null)
    assertFalse(mine.exists())
  }
}
