// No markup, file names, URLs or command syntax are interpreted here.
function read(line, pending) {
  if ((pending !== "word" && pending !== "passage") || typeof line !== "string" || line.length > 12500) return ""
  try {
    const answer = JSON.parse(line)
    if (answer.action !== pending || typeof answer.text !== "string") return ""
    if (answer.text.length > 6000 || /[^\n\x20-\x7e]/.test(answer.text)) return ""
    if (pending === "word" && (answer.text.length > 128 || answer.text.includes("\n"))) return ""
    // Reflow the 64-column book while preserving verse boundaries.
    return answer.text.trim().replace(/([^\n])\n(?!\n|\d+:\d+ )/g, "$1 ")
  } catch (_) {
    return ""
  }
}
