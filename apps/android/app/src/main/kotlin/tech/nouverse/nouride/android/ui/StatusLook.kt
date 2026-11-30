package tech.nouverse.nouride.android.ui

import tech.nouverse.nouride.android.server.Reply
import tech.nouverse.nouride.android.server.ServerState.Phase

/**
 * The cat's pose, each meaning what it means in the dashboard (Nouride's design rules): waving to greet, and to say
 * goodbye while turning off; riding its scooter while something is on its way; a thumbs up when it went well; sad
 * beside an unplugged cable when something failed or there is no network.
 */
enum class Mascot { HELLO, RIDE, THUMBS, UNPLUGGED }

/** The colour of the card around the cat. */
enum class Tone { CALM, BUSY, GOOD, WARN }

/**
 * The one big button, or none while the app is busy and there is nothing to press. ELSEWHERE: this device cannot run
 * Nouride, so the button opens the address of another computer.
 */
enum class Action { START, OPEN, RETRY, ELSEWHERE, NONE }

/** Which sentence the screen says. Each has a title and a body in `strings.xml`. */
enum class Words {
  OFF, SETTING_UP, STARTING, WAKING, RUNNING, RESTARTING, STOPPING, FAILED, UNSUPPORTED,
  REMOTE_CHECKING, REMOTE_RUNNING, REMOTE_DOWN, REMOTE_UNSURE, REMOTE_RECONNECTING,
}

data class Look(val mascot: Mascot, val tone: Tone, val words: Words, val action: Action, val busy: Boolean)

/**
 * What a person sees for each state of the server. The phases are the service's own; a person never reads one: the
 * users are not technical, so each phase becomes a sentence, a pose and at most one button. Pure, so a new phase
 * cannot ship without its words: the `when` below does not compile until it has them.
 */
object StatusLook {
  fun of(phase: Phase, answering: Boolean): Look = when (phase) {
    Phase.STOPPED -> Look(Mascot.HELLO, Tone.CALM, Words.OFF, Action.START, busy = false)
    Phase.EXTRACTING, Phase.INSTALLING -> Look(Mascot.RIDE, Tone.BUSY, Words.SETTING_UP, Action.NONE, busy = true)
    Phase.STARTING -> Look(Mascot.RIDE, Tone.BUSY, Words.STARTING, Action.NONE, busy = true)
    // Running is only "ready" once Nouride answers: the process can be up before its web server is.
    Phase.RUNNING ->
      if (answering) Look(Mascot.THUMBS, Tone.GOOD, Words.RUNNING, Action.OPEN, busy = false)
      else Look(Mascot.RIDE, Tone.BUSY, Words.WAKING, Action.NONE, busy = true)
    Phase.RESTARTING -> Look(Mascot.RIDE, Tone.BUSY, Words.RESTARTING, Action.NONE, busy = true)
    Phase.STOPPING -> Look(Mascot.HELLO, Tone.CALM, Words.STOPPING, Action.NONE, busy = true)
    Phase.FAILED -> Look(Mascot.UNPLUGGED, Tone.WARN, Words.FAILED, Action.RETRY, busy = false)
    // Trying again cannot help: the way on is Nouride on another computer.
    Phase.UNSUPPORTED -> Look(Mascot.UNPLUGGED, Tone.WARN, Words.UNSUPPORTED, Action.ELSEWHERE, busy = false)
  }

  /**
   * Asked again, how long the card says it is reconnecting at the least, so a quick answer (no network fails at once)
   * does not look as if Try again did nothing.
   */
  const val ASKED_AGAIN_SHOWN_MS = 1_000L

  /**
   * Nouride on another computer, by what its `/health` said ([reply], null before the phone has asked), and whether the
   * person asked again (`spec/remote-state.md`). Open is offered whenever it may work, and only a computer that does not
   * answer at all asks for Try again. Asked again, the card says it is reconnecting, with no button, until the new answer
   * is in: the last answer, or the waving cat with Open, read as Nouride running while it was not.
   */
  fun remote(reply: Reply?, askedAgain: Boolean = false): Look = if (askedAgain) {
    Look(Mascot.RIDE, Tone.BUSY, Words.REMOTE_RECONNECTING, Action.NONE, busy = true)
  } else when (reply) {
    null -> Look(Mascot.HELLO, Tone.CALM, Words.REMOTE_CHECKING, Action.OPEN, busy = false)
    Reply.ANSWERS -> Look(Mascot.THUMBS, Tone.GOOD, Words.REMOTE_RUNNING, Action.OPEN, busy = false)
    Reply.DOWN -> Look(Mascot.UNPLUGGED, Tone.WARN, Words.REMOTE_DOWN, Action.RETRY, busy = false)
    Reply.UNSURE -> Look(Mascot.HELLO, Tone.CALM, Words.REMOTE_UNSURE, Action.OPEN, busy = false)
  }

  /** Whether "Turn off" is offered: whenever Nouride is on or on its way, never when it is off already. */
  fun canTurnOff(phase: Phase): Boolean =
    phase != Phase.STOPPED && phase != Phase.STOPPING && phase != Phase.FAILED && phase != Phase.UNSUPPORTED

  /** Whether "Use from another device" is offered: only when there is something to reach. */
  fun canShare(look: Look): Boolean = look.action == Action.OPEN
}
