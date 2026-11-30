package tech.nouverse.nouride.android.spec

import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import tech.nouverse.nouride.android.server.Reply
import tech.nouverse.nouride.android.ui.Look
import tech.nouverse.nouride.android.ui.StatusLook

/** What Home's card says about Nouride on another computer, from `spec/fixtures/remote-state.json`, which the desktop's tests read too. */
class RemoteStateSpecTest {
  private val spec = Spec.fixture("remote-state.json")

  private fun asMap(look: Look): Map<String, Any> = mapOf(
    "words" to look.words.name.lowercase(),
    "mascot" to look.mascot.name.lowercase(),
    "tone" to look.tone.name.lowercase(),
    "action" to look.action.name.lowercase(),
    "busy" to look.busy,
  )

  private fun asMap(json: JSONObject): Map<String, Any> = json.keys().asSequence().associateWith { json.get(it) }

  @Test
  fun `every state looks as the spec says`() {
    val cases = Spec.cases(spec, "states")
    assertTrue(cases.size >= 8)
    for (case in cases) {
      val reply = if (case.isNull("reply")) null else Reply.valueOf(case.getString("reply").uppercase())
      val look = StatusLook.remote(reply, case.getBoolean("asked_again"))
      assertEquals(case.toString(), asMap(Spec.expected(case) as JSONObject), asMap(look))
    }
  }

  @Test
  fun `reconnecting stays up as long as the spec says`() {
    assertEquals(spec.getLong("asked_again_shown_ms"), StatusLook.ASKED_AGAIN_SHOWN_MS)
  }
}
