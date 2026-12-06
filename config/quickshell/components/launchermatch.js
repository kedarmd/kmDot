// Pure launcher string/fuzzy matching and scoring helpers.
// Stateless and Qt-free so node --test can exercise them directly.

function toStr(v) {
  if (v === undefined || v === null) return ""
  if (typeof v === "string") return v
  if (Array.isArray(v)) return v.join(" ")
  if (typeof v === "object" && typeof v.join === "function") return v.join(" ")
  return String(v)
}

function fieldScore(field, q) {
  const t = toStr(field).toLowerCase()
  const p = String(q || "").toLowerCase()
  if (!t || !p) return -1

  if (t === p) return 100000
  const sub = t.indexOf(p)
  if (sub >= 0) return 50000 - sub

  let score = 0
  let ti = 0
  let last = -2
  let consecutive = 0
  let first = -1
  for (let qi = 0; qi < p.length; qi++) {
    const ch = p[qi]
    let matched = false
    while (ti < t.length) {
      if (t[ti] === ch) {
        if (first < 0) first = ti
        if (last === ti - 1) {
          consecutive++
          score += 8
        } else {
          consecutive = 0
        }
        score += 2
        last = ti
        ti++
        matched = true
        break
      }
      ti++
    }
    if (!matched) return -1
  }
  if (first === 0) score += 50
  else if (first > 0) score += Math.max(0, 25 - first)
  score += Math.min(consecutive, 6) * 2
  return score
}

function matchScore(item, p) {
  let best = -1
  for (const f of [item.label, item.subtitle]) {
    if (f === undefined || f === null) continue
    const s = fieldScore(f, p)
    if (s >= 0) best = Math.max(best, s)
  }
  return best
}

function filterAndSort(items, q, scoreFn) {
  const out = []
  if (!q) {
    for (const it of items) out.push({ item: it, score: 0 })
    return out
  }
  const p = String(q).toLowerCase()
  const scorer = scoreFn || matchScore
  for (const it of items) {
    const s = scorer(it, p)
    if (s < 0) continue
    out.push({ item: it, score: s })
  }
  out.sort((a, b) => b.score - a.score)
  return out
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { toStr, fieldScore, matchScore, filterAndSort }
}
