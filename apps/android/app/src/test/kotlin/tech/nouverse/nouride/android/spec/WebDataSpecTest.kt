package tech.nouverse.nouride.android.spec

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/**
 * What the dashboard keeps in this app's web view stays there (`spec/web-data.md`): the conversations it opens with, its
 * files and the session. The web view itself cannot run here, so the app's own sources are read for the words of
 * `spec/fixtures/web-data.json`, which the desktop's and the iOS app's tests read too.
 */
class WebDataSpecTest {
  private val spec = Spec.fixture("web-data.json").getJSONObject("android")
  private val root = File(System.getProperty("nouride.spec")!!).parentFile!!
  private val sources = File(root, "apps/android/app/src/main").walk().filter { it.extension in listOf("kt", "java", "xml") }.toList()

  @Test
  fun `no source clears what the dashboard keeps, nor keeps nothing of it`() {
    assertTrue("the app's sources are not at ${root.path}", sources.any { it.name == "DashboardActivity.kt" })
    val never = Spec.strings(spec.getJSONArray("never"))
    assertTrue("no words to look for", never.isNotEmpty())
    val found = sources.flatMap { file -> never.filter { it in file.readText() }.map { "${file.name}: $it" } }
    assertEquals(emptyList<String>(), found)
  }

  @Test
  fun `the dashboard's web view has its storage on`() {
    val dashboard = sources.single { it.name == "DashboardActivity.kt" }.readText()
    for (needed in Spec.strings(spec.getJSONArray("needs"))) assertTrue("$needed is not in DashboardActivity.kt", needed in dashboard)
  }

  @Test
  fun `the session is written down as the dashboard goes out of sight`() {
    val dashboard = sources.single { it.name == "DashboardActivity.kt" }.readText()
    val onPause = Regex("""override fun onPause\(\) \{(.*?)\n  }""", RegexOption.DOT_MATCHES_ALL).find(dashboard)?.groupValues?.get(1).orEmpty()
    val needed = Spec.strings(spec.getJSONArray("onPause"))
    assertTrue("no words to look for", needed.isNotEmpty())
    for (one in needed) assertTrue("$one is not in the onPause of DashboardActivity.kt", one in onPause)
  }
}
