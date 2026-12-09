package tech.nouverse.nouride.android.server

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class RemoteHostTest {
  @Test
  fun `an address typed without a scheme is the tunnel's, over https`() {
    assertEquals("https://nouride.example.com", RemoteHost.base("nouride.example.com"))
    assertEquals("https://nouride.example.com", RemoteHost.base("  nouride.example.com/  "))
    assertEquals("https://nouride.example.com", RemoteHost.base("https://nouride.example.com"))
    assertEquals("https://nouride.example.com", RemoteHost.base("HTTPS://nouride.example.com/"))
  }

  @Test
  fun `a port is kept, and the dashboard's own address becomes the machine it is on`() {
    assertEquals("https://nouride.example.com:8443", RemoteHost.base("https://nouride.example.com:8443"))
    assertEquals("https://nouride.example.com:8443", RemoteHost.base("nouride.example.com:8443"))
    // Pasted out of a chat, a dashboard link is the machine, not a path.
    assertEquals("https://nouride.example.com", RemoteHost.base("https://nouride.example.com/dashboard/"))
    assertEquals("https://nouride.example.com", RemoteHost.base("https://nouride.example.com/dashboard"))
    // A host that is only an address, as a tunnel's own subdomain is.
    assertEquals("https://box.tail1234.ts.net", RemoteHost.base("box.tail1234.ts.net"))
  }

  @Test
  fun `plain http over the internet is refused, and so is anything that is not an address`() {
    assertNull(RemoteHost.base("http://nouride.example.com"))
    assertNull(RemoteHost.base("http://203.0.113.20:18254"))
    assertNull(RemoteHost.base("ftp://nouride.example.com"))
    assertNull(RemoteHost.base(""))
    assertNull(RemoteHost.base("   "))
    assertNull(RemoteHost.base("nouride example.com"))
    assertNull(RemoteHost.base("https://nouride.example.com/agents"))
    assertNull(RemoteHost.base("https://nouride.example.com?token=1"))
    assertNull(RemoteHost.base("https://nouride.example.com#/agents"))
    assertNull(RemoteHost.base("https://"))
    assertNull(RemoteHost.base("https://" + "a".repeat(250) + ".example.com"))
  }

  @Test
  fun `https's own port is dropped, so the origin matches the links the dashboard writes`() {
    assertEquals("https://nouride.example.com", RemoteHost.base("https://nouride.example.com:443"))
    assertEquals("https://nouride.example.com", RemoteHost.base("nouride.example.com:443/dashboard/"))
    assertEquals("https://nouride.example.com", RemoteHost.base("https://Nouride.Example.com"))
  }

  @Test
  fun `each refusal says why, so the screen can say what to do`() {
    assertEquals(RemoteHost.Read.Empty, RemoteHost.read("  "))
    assertEquals(RemoteHost.Read.PlainHttp, RemoteHost.read("http://nouride.example.com"))
    assertEquals(RemoteHost.Read.PlainHttp, RemoteHost.read("HTTP://nouride.example.com"))
    assertEquals(RemoteHost.Read.NotAnAddress, RemoteHost.read("nouride example.com"))
    assertEquals(RemoteHost.Read.NotAnAddress, RemoteHost.read("ftp://nouride.example.com"))
    assertEquals(RemoteHost.Read.Address("https://nouride.example.com"), RemoteHost.read("nouride.example.com"))
  }

  @Test
  fun `an address is shown without its scheme`() {
    assertEquals("nouride.example.com", RemoteHost.shown("https://nouride.example.com"))
    assertEquals("nouride.example.com:8443", RemoteHost.shown("https://nouride.example.com:8443"))
  }

  @Test
  fun `http is taken to a private address, and a bare one is http`() {
    assertEquals("http://192.168.0.20:18254", RemoteHost.base("http://192.168.0.20:18254"))
    assertEquals("http://192.168.0.20:18254", RemoteHost.base("192.168.0.20:18254"))
    assertEquals("http://100.101.102.103:18254", RemoteHost.base("100.101.102.103:18254"))
    assertEquals("http://nouride.local:18254", RemoteHost.base("nouride.local:18254"))
    assertEquals("http://[fd12:3456:789a::1]:18254", RemoteHost.base("http://[FD12:3456:789A:0:0:0:0:1]:18254"))
    // https stays https when it is typed, and is shown whole, or typing it again would read as http.
    assertEquals("https://192.168.0.20:8443", RemoteHost.base("https://192.168.0.20:8443"))
    assertEquals("https://192.168.0.20:8443", RemoteHost.shown("https://192.168.0.20:8443"))
    assertEquals("192.168.0.20:18254", RemoteHost.shown("http://192.168.0.20:18254"))
  }

  @Test
  fun `an IPv6 address is written in its shortest form, an IPv4 tail as two groups`() {
    assertEquals("http://[fd00::1]", RemoteHost.base("http://[fd00:0:0:0:0:0:0:1]"))
    assertEquals("http://[fd00:0:1::1]", RemoteHost.base("http://[fd00:0:1:0:0:0:0:1]"))
    assertEquals("http://[fd00:1:0:1:1:1:1:1]", RemoteHost.base("http://[fd00:1:0:1:1:1:1:1]"))
    assertEquals("http://[fd00::c0a8:14]", RemoteHost.base("http://[fd00::192.168.0.20]"))
    assertEquals("https://[::]", RemoteHost.base("https://[::]"))
    assertEquals(RemoteHost.Read.NotAnAddress, RemoteHost.read("http://[fd00::1::2]"))
    assertEquals(RemoteHost.Read.NotAnAddress, RemoteHost.read("http://[1:2:3:4:5:6:7:8:9]"))
    assertEquals(RemoteHost.Read.NotAnAddress, RemoteHost.read("http://[fd00::12345]"))
  }

  /**
   * Android allows cleartext for the whole app now (`network_security_config.xml` cannot name a range), so this is the
   * gate: every request the app makes asks it before anything leaves the phone.
   */
  @Test
  fun `plain http is opened only on a private network or this phone, https anywhere`() {
    assertTrue(RemoteHost.opens("http://127.0.0.1:18254/dashboard/"))
    assertTrue(RemoteHost.opens("http://192.168.0.20:18254/health"))
    assertTrue(RemoteHost.opens("HTTP://10.0.0.5/dashboard/assets/app.js"))
    assertTrue(RemoteHost.opens("http://100.101.102.103:18254/api/files/a.pdf?x=1"))
    assertTrue(RemoteHost.opens("http://nouride.local/dashboard/"))
    assertTrue(RemoteHost.opens("http://[fd12:3456:789a::1]:18254/health"))
    assertTrue(RemoteHost.opens("https://nouride.example.com/health"))
    assertTrue(RemoteHost.opens("https://203.0.113.20/"))
    assertTrue(RemoteHost.opens("blob:http://192.168.0.20:18254/1b2c"))
    assertTrue(RemoteHost.opens("data:text/plain,hello"))
    assertFalse(RemoteHost.opens("http://nouride.example.com/health"))
    assertFalse(RemoteHost.opens("http://203.0.113.20:18254/dashboard/"))
    assertFalse(RemoteHost.opens("HTTP://example.org/pixel.gif"))
    assertFalse(RemoteHost.opens("http://172.32.0.1/"))
    assertFalse(RemoteHost.opens("http://[2001:db8::1]/"))
    assertFalse(RemoteHost.opens("http://010.0.0.1/"))
    assertFalse(RemoteHost.opens("http://"))
    assertFalse(RemoteHost.opens("http:// not a url"))
  }

  @Test
  fun `the dashboard is the same path as the phone's own`() {
    assertEquals("https://nouride.example.com/dashboard/", RemoteHost.dashboard(RemoteHost.base("nouride.example.com")!!))
  }
}
