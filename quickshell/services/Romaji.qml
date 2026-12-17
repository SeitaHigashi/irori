pragma Singleton
import QtQuick
import Quickshell

// Kana read back as romaji, for searching Latin names while a Japanese IME is on ("ふぃれふぉx" → "firefox").
// The IME owns the keyboard on Wayland, so the keys themselves never reach us: only the kana do.
// variants(s) gives the Hepburn (shi, chi, tsu, fu, ji) and Kunrei (si, ti, tu, hu, zi) readings, since
// Mozc turns both spellings into the same kana; [] when s has no kana or full-width letters. Stateless.
Singleton {
  id: root

  // One entry per kana: a string, or [Hepburn, Kunrei] where they differ.
  readonly property var kana: ({
    "あ": "a", "い": "i", "う": "u", "え": "e", "お": "o",
    "か": "ka", "き": "ki", "く": "ku", "け": "ke", "こ": "ko",
    "さ": "sa", "し": ["shi", "si"], "す": "su", "せ": "se", "そ": "so",
    "た": "ta", "ち": ["chi", "ti"], "つ": ["tsu", "tu"], "て": "te", "と": "to",
    "な": "na", "に": "ni", "ぬ": "nu", "ね": "ne", "の": "no",
    "は": "ha", "ひ": "hi", "ふ": ["fu", "hu"], "へ": "he", "ほ": "ho",
    "ま": "ma", "み": "mi", "む": "mu", "め": "me", "も": "mo",
    "や": "ya", "ゆ": "yu", "よ": "yo",
    "ら": "ra", "り": "ri", "る": "ru", "れ": "re", "ろ": "ro",
    "わ": "wa", "ゐ": "wi", "ゑ": "we", "を": "wo", "ん": "n",
    "が": "ga", "ぎ": "gi", "ぐ": "gu", "げ": "ge", "ご": "go",
    "ざ": "za", "じ": ["ji", "zi"], "ず": "zu", "ぜ": "ze", "ぞ": "zo",
    "だ": "da", "ぢ": "di", "づ": "du", "で": "de", "ど": "do",
    "ば": "ba", "び": "bi", "ぶ": "bu", "べ": "be", "ぼ": "bo",
    "ぱ": "pa", "ぴ": "pi", "ぷ": "pu", "ぺ": "pe", "ぽ": "po", "ゔ": "vu",
    "ぁ": "xa", "ぃ": "xi", "ぅ": "xu", "ぇ": "xe", "ぉ": "xo", "ゃ": "xya", "ゅ": "xyu", "ょ": "xyo", "ゎ": "xwa", "っ": "xtu",
    "ー": "-", "。": ".", "、": ",", "・": "/", "「": "[", "」": "]", "〜": "~"
  })
  // Small kana that join the one before: ゃゅょ make きゃ = kya / しゃ = sha, ぁぃぅぇぉ make ふぁ = fa, てぃ = thi.
  readonly property var small: ({ "ゃ": "a", "ゅ": "u", "ょ": "o", "ぁ": "a", "ぃ": "i", "ぅ": "u", "ぇ": "e", "ぉ": "o" })
  readonly property var lead: ({ "ふ": "f", "ゔ": "v", "う": "w", "て": "th", "で": "dh" })

  function variants(s) {
    if (!/[\u3041-\u30ff\uff01-\uff5e]/.test(s)) return [];
    const t = s.normalize("NFKC").replace(/[\u30a1-\u30f6]/g, c => String.fromCharCode(c.charCodeAt(0) - 0x60)).toLowerCase();
    const out = ["", ""];
    let tie = "";   // っ waits for the next syllable's consonant
    for (let i = 0; i < t.length; i++) {
      const c = t[i], v = small[t[i + 1]];
      let r = kana[c];
      if (c === "っ" && i + 1 < t.length) { tie = "っ"; continue; }
      if (r === undefined) r = c;
      r = [].concat(r);
      if (r.length === 1) r.push(r[0]);
      if (kana[c] !== undefined && c !== "っ" && v !== undefined && !(c in small)) {
        const y = "ゃゅょ".includes(t[i + 1]);
        r = r.map(b => y ? (/^(sh|ch|j)/.test(b) ? b.slice(0, -1) : b.slice(0, -1) + "y") + v
                         : (lead[c] ?? b.slice(0, -1)) + v);
        i++;
      }
      if (tie) {
        r = r.map(b => /^[b-df-hj-np-tv-z]/.test(b) && b[0] !== "n" ? b[0] + b : "xtu" + b);
        tie = "";
      }
      out[0] += r[0];
      out[1] += r[1];
    }
    return out[0] === out[1] ? [out[0]] : out;
  }
}
