package tech.nouverse.nouride.android.server

import java.net.URI

/**
 * The address of a Nouride that runs on another machine, which this phone opens instead of running one itself: a
 * computer at home reached through a Cloudflare tunnel, a machine on the same Wi-Fi or the same tailnet, or any other
 * machine with an HTTPS address in front of it.
 *
 * A person is handed that address once and types it, so what is taken here is generous: with or without a scheme, with
 * a port, or with the dashboard's own address pasted straight out of a chat. With no scheme, a private address is
 * `http` (a Nouride on the same network has no certificate) and any other name `https` (a tunnel is https).
 *
 * `http` is taken to a private address only ([private]). Over the internet a dashboard is a login: a password on the
 * wire. Android itself no longer stands in the way (`res/xml/network_security_config.xml` cannot name a range of
 * addresses, so it allows cleartext), which makes [opens] the one gate: everything the app asks over the network goes
 * through it. Pure, so every shape a person may type is tested without a phone (`spec/remote-address.md`).
 */
object RemoteHost {
  /** The dashboard's own path. A pasted dashboard address becomes the machine it is on. */
  private const val DASHBOARD_PATH = "/dashboard"

  /** Long enough for a tunnel's own name, short enough that nothing else is in there. */
  private const val MAX = 200

  private const val HTTP_PORT = 80
  private const val HTTPS_PORT = 443

  /** What a port may be. `java.net.URI` reads any number of digits as one, 99999 included. */
  private val PORTS = 1..65535

  /** What a person typed, read: an address to open, or why it cannot be one, each with its own sentence on screen. */
  sealed class Read {
    data class Address(val base: String) : Read()

    /** Nothing typed. */
    object Empty : Read()

    /** `http://` to a machine that is not on a private network: said on its own, as `https://` is what fixes it. */
    object PlainHttp : Read()

    /** Something with a space in it, another scheme, a query or a fragment, a path that is not the dashboard's. */
    object NotAnAddress : Read()
  }

  /** The base URL of the Nouride at [typed], or why there is none. */
  fun read(typed: String): Read {
    val text = typed.trim()
    if (text.isEmpty()) return Read.Empty
    if (text.length > MAX || text.any { it.isWhitespace() }) return Read.NotAnAddress
    val bare = "://" !in text
    val uri = parse(if (bare) "https://$text" else text) ?: return Read.NotAnAddress
    val given = uri.scheme?.lowercase()
    if (given != "http" && given != "https") return Read.NotAnAddress
    val host = host(uri) ?: return Read.NotAnAddress
    val private = private(host)
    if (given == "http" && !private) return Read.PlainHttp
    val scheme = if (bare && private) "http" else given
    val path = uri.path.orEmpty().removeSuffix("/")
    if (path.isNotEmpty() && path != DASHBOARD_PATH) return Read.NotAnAddress
    if (uri.query != null || uri.fragment != null) return Read.NotAnAddress
    if (uri.port != -1 && uri.port !in PORTS) return Read.NotAnAddress
    // A scheme's own port is dropped: kept, the origin would not match the links the dashboard writes (`LinkPolicy`).
    val own = if (scheme == "http") HTTP_PORT else HTTPS_PORT
    val port = if (uri.port == -1 || uri.port == own) "" else ":${uri.port}"
    return Read.Address("$scheme://$host$port")
  }

  /** The base URL of the Nouride at [typed], or null when it cannot be one. */
  fun base(typed: String): String? = (read(typed) as? Read.Address)?.base

  /**
   * How an address is shown to a person, and what the field is filled with: the shortest thing they can type that
   * reads as this address again. That is the address without its scheme, unless the scheme is not the one a bare
   * address would be given (`https://` to a private address).
   */
  fun shown(base: String): String {
    val bare = base.substringAfter("://")
    return if (base(bare) == base) bare else base
  }

  /** Whether an address is opened unencrypted, which the address screen says under the field as it is typed. */
  fun plain(base: String): Boolean = base.startsWith("http://")

  /** The dashboard at that machine, which is what this app opens: the same path as the phone's own. */
  fun dashboard(base: String): String = "$base$DASHBOARD_PATH/"

  /**
   * Whether the app may ask [url] over the network at all: `https` anywhere, `http` only on a private network or this
   * phone. The WebView's every request, the question to the other computer's `/health` and a download each ask this
   * first. What is not `http` or `https` (a `blob:` or `data:` the page made itself) never reaches the network.
   */
  fun opens(url: String): Boolean {
    if (!url.regionMatches(0, "http:", 0, 5, ignoreCase = true)) return true
    val host = parse(url)?.let { host(it) } ?: return false
    return private(host)
  }

  /**
   * The machine's name or address, lower-cased, an IPv6 address in its shortest form and in brackets; null for what is
   * no host. An IPv4 address is four plain numbers: what a browser would read as one (`127.1`, `010.0.0.1`) is another
   * machine than the one typed, and `java.net.URI` takes a leading zero.
   */
  private fun host(uri: URI): String? {
    val host = uri.host?.takeIf { it.isNotEmpty() }?.lowercase() ?: return null
    if (host.startsWith("[")) return ipv6(host.removeSurrounding("[", "]"))?.let { "[${shortest(it)}]" }
    if (host.all { it.isDigit() || it == '.' } && ipv4(host) == null) return null
    return host
  }

  /**
   * Whether [host] is on a private network, where `http` is taken: the same network (10/8, 172.16/12, 192.168/16), a
   * tailnet (100.64/10), this phone (127/8, `localhost`, `::1`), a name the local network gives (`.local`), and IPv6's
   * own private ranges (fc00::/7, fe80::/10).
   */
  private fun private(host: String): Boolean {
    if (host.startsWith("[")) {
      val groups = ipv6(host.removeSurrounding("[", "]")) ?: return false
      val loopback = groups.dropLast(1).all { it == 0 } && groups.last() == 1
      return loopback || groups[0] and 0xfe00 == 0xfc00 || groups[0] and 0xffc0 == 0xfe80
    }
    val ip = ipv4(host)
    if (ip != null) {
      val (a, b) = ip
      return a == 10 || a == 127 || (a == 172 && b in 16..31) || (a == 192 && b == 168) || (a == 100 && b in 64..127)
    }
    return host == "localhost" || (host.endsWith(".local") && host.length > ".local".length)
  }

  /** Four numbers of 0 to 255 with dots between, none written with a leading zero; null for anything else. */
  private fun ipv4(host: String): List<Int>? {
    val parts = host.split('.')
    if (parts.size != 4) return null
    return parts.map { part ->
      if (part.isEmpty() || part.length > 3 || !part.all { it.isDigit() } || (part.length > 1 && part[0] == '0')) return null
      part.toInt().takeIf { it <= 255 } ?: return null
    }
  }

  /** An IPv6 address as its eight groups, an IPv4 tail included; null for what is not one (a zone, a ninth group). */
  private fun ipv6(text: String): List<Int>? {
    val halves = text.split("::")
    if (halves.size > 2) return null
    val head = groups(halves[0]) ?: return null
    if (halves.size == 1) return head.takeIf { it.size == 8 }
    val tail = groups(halves[1]) ?: return null
    val gap = 8 - head.size - tail.size
    return if (gap < 1) null else head + List(gap) { 0 } + tail
  }

  private fun groups(text: String): List<Int>? {
    if (text.isEmpty()) return emptyList()
    val parts = text.split(':')
    return parts.flatMapIndexed { i, part ->
      if (i == parts.lastIndex && '.' in part) {
        val (a, b, c, d) = ipv4(part) ?: return null
        listOf(a shl 8 or b, c shl 8 or d)
      } else {
        if (part.isEmpty() || part.length > 4 || !part.all { it.isDigit() || it.lowercaseChar() in 'a'..'f' }) return null
        listOf(part.toInt(16))
      }
    }
  }

  /** RFC 5952's form, which the desktop app writes too: lower case, the longest run of two or more zeros as `::`. */
  private fun shortest(groups: List<Int>): String {
    var best = -1
    var length = 0
    var i = 0
    while (i < groups.size) {
      if (groups[i] != 0) {
        i++
        continue
      }
      var end = i
      while (end < groups.size && groups[end] == 0) end++
      if (end - i > length && end - i >= 2) {
        best = i
        length = end - i
      }
      i = end
    }
    if (best == -1) return groups.joinToString(":") { it.toString(16) }
    val head = groups.take(best).joinToString(":") { it.toString(16) }
    val tail = groups.drop(best + length).joinToString(":") { it.toString(16) }
    return "$head::$tail"
  }

  private fun parse(text: String): URI? = try {
    URI(text)
  } catch (e: Exception) {
    null
  }
}
