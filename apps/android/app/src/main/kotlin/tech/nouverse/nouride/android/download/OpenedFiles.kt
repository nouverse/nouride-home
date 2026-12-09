package tech.nouverse.nouride.android.download

import java.io.File

/**
 * Where a file the app shows itself is kept while its screen is open (`spec/file-opened.md`): a folder of its own in
 * the app's cache, `opened/<id>/<name>`, removed when the screen closes. Never Downloads: nothing is kept that the
 * person did not ask to keep. Pure paths, so what another app may be handed is tested without a phone.
 */
object OpenedFiles {
  private const val DIR = "opened"

  /** An opening's id: a UUID, written as `java.util.UUID` writes it. */
  private val ID = Regex("[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}")

  fun root(cache: File): File = File(cache, DIR)

  /** The file of opening [id], named [name] (already made safe by `Downloads.name`), its folder made. */
  fun place(cache: File, id: String, name: String): File = File(File(root(cache), id).apply { mkdirs() }, name)

  /**
   * The file a share's address names, `content://…/<id>/<name>`, or null: only a file that stands directly in one
   * opening's folder. Another app is handed this address, so nothing in it is trusted: no other shape, no `..`, and
   * the file it lands on must be inside the folder.
   */
  fun resolve(cache: File, segments: List<String>): File? {
    if (segments.size != 2) return null
    val (id, name) = segments
    if (!ID.matches(id) || name.isEmpty() || name == "." || name == ".." || '/' in name || '\\' in name) return null
    val file = File(File(root(cache), id), name)
    if (!file.isFile) return null
    val inside = file.canonicalPath.startsWith(root(cache).canonicalPath + File.separator)
    return if (inside) file else null
  }

  /** Removes the opening [file] stands in: when its screen closes. */
  fun remove(cache: File, file: File) {
    val folder = file.parentFile ?: return
    if (folder.parentFile?.canonicalPath == root(cache).canonicalPath) folder.deleteRecursively()
  }

  /** Removes every opening but [keep]'s: what a screen the system ended left behind, swept as the next one opens. */
  fun sweep(cache: File, keep: File?) {
    val kept = keep?.parentFile?.name
    root(cache).listFiles()?.filter { it.name != kept }?.forEach { it.deleteRecursively() }
  }
}
