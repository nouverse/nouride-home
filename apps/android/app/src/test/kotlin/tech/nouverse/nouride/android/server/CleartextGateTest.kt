package tech.nouverse.nouride.android.server

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Android lets the whole app speak plain HTTP (`network_security_config.xml` cannot name a range of addresses), so the
 * app's own rule is the gate: `RemoteHost.opens`, asked before anything leaves the phone. These hold it in place.
 */
class CleartextGateTest {
  private val sources = listOf(File("src/main/kotlin"), File("app/src/main/kotlin")).first { it.isDirectory }

  private fun source(name: String): String = sources.walk().first { it.name == name }.readText()

  @Test
  fun `an address on the internet is not asked over plain http, whatever was kept`() {
    var asked = 0
    val health = HealthPoller("http://203.0.113.20:18254/health", 0) { asked++ }.check()
    assertEquals(0, health.httpCode)
    assertEquals(HealthPoller.REFUSED, health.error)
    assertEquals(Reply.DOWN, RemoteReply.of(health))
    assertEquals(0, asked)
  }

  /** A new place that opens a connection is a decision: which addresses it may reach, and how that is held. */
  @Test
  fun `every connection the app opens is to this phone, checked by the gate, or https by its own rule`() {
    val opening = sources.walk().filter { it.extension == "kt" && "openConnection()" in it.readText() }.map { it.name }.toSet()
    val gated = setOf("HealthPoller.kt", "DashboardDownloads.kt", "PdfActivity.kt")
    // Nouride.ORIGIN or the loopback's sign-in only; and `UpdateFeed`, which takes https and 127.0.0.1 alone.
    val loopbackOrHttps = setOf("NourideUpdates.kt", "LocalDevice.kt", "CallbackCatcher.kt", "Updates.kt")
    assertEquals(gated + loopbackOrHttps, opening)
    for (name in gated) assertTrue(name, "RemoteHost.opens(url)" in source(name))
  }

  @Test
  fun `every request of the dashboard's WebView passes the gate`() {
    val dashboard = source("DashboardActivity.kt")
    val intercept = dashboard.substringAfter("override fun shouldInterceptRequest", "")
    assertTrue(intercept.substringBefore("override fun").contains("RemoteHost.opens(request.url.toString())"))
  }

  @Test
  fun `the manifest's network rule allows plain http, which is why the gate exists`() {
    val config = listOf(File("src/main/res/xml"), File("app/src/main/res/xml")).first { it.isDirectory }.resolve("network_security_config.xml").readText()
    assertTrue(config, """<base-config cleartextTrafficPermitted="true" />""" in config)
  }
}
