.pragma library

// Reading the files bin/watch writes. They are local files written by this
// plugin, but still files on disk: take only well-formed values, and bound
// what is kept.

var historyLimit = 100

function basename(path) {
  var slash = path.lastIndexOf("/")
  return slash >= 0 ? path.slice(slash + 1) : path
}

function dirname(path) {
  var slash = path.lastIndexOf("/")
  return slash > 0 ? path.slice(0, slash) : "/"
}

function isId(value) {
  return typeof value === "string" && /^[0-9]{1,20}$/.test(value)
}

// history.jsonl, oldest first, to entries newest first:
// { path, name, time, dev, ino } with time in epoch milliseconds. dev and ino
// stay strings (an inode can exceed what a JS number holds exactly); entries
// without them can't be checked before opening, so they are left out.
function parseHistory(text) {
  var lines = String(text || "").split("\n")
  var entries = []
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i]
    if (!line || line.length > 8192) continue
    var entry
    try { entry = JSON.parse(line) } catch (error) { continue }
    if (!entry || typeof entry.path !== "string") continue
    if (entry.path.charAt(0) !== "/" || entry.path.length > 4096) continue
    var time = Number(entry.time)
    if (!isFinite(time) || time <= 0) continue
    if (!isId(entry.dev) || !isId(entry.ino)) continue
    entries.push({ path: entry.path, name: basename(entry.path).slice(0, 255), time: time, dev: entry.dev, ino: entry.ino })
  }
  entries.reverse()
  return entries.slice(0, historyLimit)
}

// seen.json: when the list was last opened, in epoch milliseconds.
function parseSeen(text) {
  try {
    var value = Number(JSON.parse(String(text || "{}")).seenAt)
    return isFinite(value) && value > 0 ? value : 0
  } catch (error) {
    return 0
  }
}

// status.json: { folder, problem }. problem is "" or a key under status.*.
var problems = ["missingInotify", "watchFailed"]

function parseStatus(text) {
  var status = { folder: "", problem: "" }
  try {
    var value = JSON.parse(String(text || "{}"))
    if (value && typeof value.folder === "string" && value.folder.charAt(0) === "/" && value.folder.length <= 4096)
      status.folder = value.folder
    if (value && problems.indexOf(value.problem) !== -1) status.problem = value.problem
  } catch (error) {}
  return status
}

function countUnseen(entries, seenAt) {
  var count = 0
  for (var i = 0; i < entries.length; i++) if (entries[i].time > seenAt) count++
  return count
}
