pragma Singleton
import QtQuick
import Quickshell

// Kana read back as romaji, for searching Latin names while a Japanese IME is on ("ふぃれふぉx" → "firefox").
// The IME owns the keyboard on Wayland, so the keys themselves never reach us: only the kana do.
// Each kana keeps every spelling Mozc turns into it (こ = ko / co, ぁ = xa / la), so tokens(s) is a list of
// spelling choices, and pick(text, toks) chooses one per kana so the whole reads in order inside text.
// No string of every combination is built. Stateless.
Singleton {
  id: root

  // Spellings per kana, the common one first.
  readonly property var kana: ({
    "あ": "a", "い": ["i", "yi"], "う": ["u", "wu", "whu"], "え": "e", "お": "o",
    "か": ["ka", "ca"], "き": "ki", "く": ["ku", "cu", "qu"], "け": "ke", "こ": ["ko", "co"],
    "さ": "sa", "し": ["shi", "si", "ci"], "す": "su", "せ": ["se", "ce"], "そ": "so",
    "た": "ta", "ち": ["chi", "ti"], "つ": ["tsu", "tu"], "て": "te", "と": "to",
    "な": "na", "に": "ni", "ぬ": "nu", "ね": "ne", "の": "no",
    "は": "ha", "ひ": "hi", "ふ": ["fu", "hu"], "へ": "he", "ほ": "ho",
    "ま": "ma", "み": "mi", "む": "mu", "め": "me", "も": "mo",
    "や": "ya", "ゆ": "yu", "よ": "yo",
    "ら": "ra", "り": "ri", "る": "ru", "れ": "re", "ろ": "ro",
    "わ": "wa", "ゐ": "wi", "ゑ": "we", "を": "wo", "ん": ["n", "nn", "n'"],
    "が": "ga", "ぎ": "gi", "ぐ": "gu", "げ": "ge", "ご": "go",
    "ざ": "za", "じ": ["ji", "zi"], "ず": "zu", "ぜ": "ze", "ぞ": "zo",
    "だ": "da", "ぢ": "di", "づ": "du", "で": "de", "ど": "do",
    "ば": "ba", "び": "bi", "ぶ": "bu", "べ": "be", "ぼ": "bo",
    "ぱ": "pa", "ぴ": "pi", "ぷ": "pu", "ぺ": "pe", "ぽ": "po", "ゔ": "vu",
    "ぁ": ["xa", "la"], "ぃ": ["xi", "li"], "ぅ": ["xu", "lu"], "ぇ": ["xe", "le"], "ぉ": ["xo", "lo"],
    "ゃ": ["xya", "lya"], "ゅ": ["xyu", "lyu"], "ょ": ["xyo", "lyo"], "ゎ": ["xwa", "lwa"],
    "っ": ["xtu", "ltu", "xtsu", "ltsu"],
    "ー": "-", "。": ".", "、": ",", "・": "/", "「": "[", "」": "]", "〜": "~"
  })
  // Small kana that join the one before: ゃゅょ make きゃ = kya / しゃ = sha, ぁぃぅぇぉ make ふぁ = fa, てぃ = thi.
  readonly property var small: ({ "ゃ": "a", "ゅ": "u", "ょ": "o", "ぁ": "a", "ぃ": "i", "ぅ": "u", "ぇ": "e", "ぉ": "o" })
  readonly property var lead: ({ "ふ": ["f"], "ゔ": ["v"], "う": ["w", "wh"], "て": ["th"], "で": ["dh"], "く": ["q", "kw"],
    "い": ["y"], "つ": ["ts"], "ぐ": ["gw"], "す": ["sw"], "と": ["tw"], "ど": ["dw"] })

  function spell(c) { return [].concat(kana[c] ?? c); }

  // Spelling choices per kana (longest first), or null when s has no kana or full-width letters.
  function tokens(s) {
    if (!/[\u3041-\u30ff\uff01-\uff5e]/.test(s)) return null;
    const t = s.normalize("NFKC").replace(/[\u30a1-\u30f6]/g, c => String.fromCharCode(c.charCodeAt(0) - 0x60)).toLowerCase();
    const out = [];
    let tie = false;   // っ before a kana: doubles that kana's consonant
    for (let i = 0; i < t.length; i++) {
      const c = t[i], n = t[i + 1], v = small[n];
      if (c === "っ" && kana[n] !== undefined) { tie = true; continue; }
      let r = spell(c);
      if (c === "っ" && /[b-df-hj-np-tv-z]/.test(n ?? "")) r = [n].concat(r);   // "tt" left as っt
      if (kana[c] !== undefined && !(c in small) && v !== undefined) {
        // Joined (しゃ = sha / sya, ふぁ = fa) or typed apart (が + ぁ = gala).
        const joined = "ゃゅょ".includes(n)
          ? r.map(b => (/^(sh|ch|j)/.test(b) ? b.slice(0, -1) : b.slice(0, -1) + "y") + v)
          : (lead[c] ?? []).map(l => l + v).concat(r.map(b => b.slice(0, -1) + v));
        const apart = [];
        for (const b of r) for (const x of spell(n)) apart.push(b + x);
        r = joined.concat(apart);
        i++;
      }
      if (tie) {
        const doubled = r.filter(b => /^[b-df-hj-np-tv-z]/.test(b)).map(b => b[0] + b);
        for (const x of spell("っ")) for (const b of r) doubled.push(x + b);
        r = doubled;
        tie = false;
      }
      out.push([...new Set(r)].sort((a, b) => b.length - a.length));
    }
    return out;
  }

  // One spelling of toks that reads in order inside text (letters may skip), or "" if none does.
  // Depth first, longest spelling first; dead ends are remembered, so it stays small for names.
  function pick(text, toks) {
    const t = text.toLowerCase(), dead = new Set();
    const after = (a, p) => {
      for (const ch of a) { p = t.indexOf(ch, p); if (p < 0) return -1; p++; }
      return p;
    };
    const walk = (i, p) => {
      if (i === toks.length) return "";
      const key = i * 4096 + p;
      if (dead.has(key)) return null;
      for (const a of toks[i]) {
        const q = after(a, p);
        if (q < 0) continue;
        const rest = walk(i + 1, q);
        if (rest !== null) return a + rest;
      }
      dead.add(key);
      return null;
    };
    return walk(0, 0) ?? "";
  }

  // Whether some spelling of toks appears in text as one run of letters (for descriptions and keywords).
  function contains(text, toks) {
    const t = text.toLowerCase(), dead = new Set();
    const walk = (i, p) => {
      if (i === toks.length) return true;
      const key = i * 4096 + p;
      if (dead.has(key)) return false;
      for (const a of toks[i]) if (t.startsWith(a, p) && walk(i + 1, p + a.length)) return true;
      dead.add(key);
      return false;
    };
    for (let p = 0; p < t.length; p++) if (walk(0, p)) return true;
    return false;
  }
}
