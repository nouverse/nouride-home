package tech.nouverse.nouride.android.spec

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import tech.nouverse.nouride.android.download.Downloads
import tech.nouverse.nouride.android.download.FileOpened

class FileOpenedSpecTest {
  private val spec = Spec.fixture("file-opened.json")

  @Test
  fun `every file is shown, kept, sent out or refused as the spec says`() {
    val cases = Spec.cases(spec, "how")
    assertTrue(cases.size >= 30)
    val wrong = cases.mapNotNull { case ->
      val (url, name) = case.getString("url") to case.getString("name")
      val type = if (case.isNull("type")) null else case.getString("type")
      val got = FileOpened.how(Downloads.source(url, case.getString("origin")), type, name).name.lowercase()
      if (got == Spec.expected(case)) null else "$url as $type named $name: want ${Spec.expected(case)}, got $got"
    }
    assertEquals(emptyList<String>(), wrong)
  }
}
