// Writes the printable speech script (Markdown) from speech.js.
//   node export_speech.js [out.md]
const fs = require("fs");
const path = require("path");
// node export_speech.js compact -> ~10 min script for the compact deck  -> MPC_presentation_speech.md
// node export_speech.js full    -> ~26 min script for the detailed deck -> MPC_presentation_speech_detailed.md
const FULL = process.argv[2] === "full";
const S = require(FULL ? "./speech.js" : "./speech_compact.js");
S.slides.forEach((x) => { if (!x.sec) x.sec = Math.round(x.text.trim().split(/\s+/).length / 130 * 60 + 3); });
const OUT = path.join(__dirname, "..", "..", FULL ? "MPC_presentation_speech_detailed.md" : "MPC_presentation_speech.md");
const DECK = FULL ? "MPC_SS_vs_IO_presentation_detailed.pptx" : "MPC_SS_vs_IO_presentation.pptx";

const mmss = (s) => `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`;
const total = S.slides.reduce((a, x) => a + x.sec, 0);
const per = {};
S.slides.forEach((x) => { per[x.who] = (per[x.who] || 0) + x.sec; });

// contiguous speaker blocks
const blocks = [];
S.slides.forEach((x, i) => {
  const last = blocks[blocks.length - 1];
  if (last && last.who === x.who) { last.to = i + 1; last.sec += x.sec; }
  else blocks.push({ who: x.who, from: i + 1, to: i + 1, sec: x.sec });
});

let md = `# Speech – Model Predictive Control of a DC Motor and a Vehicle Drivetrain

State-space MPC vs input–output MPC (GPC) · ${S.speakers.G} & ${S.speakers.M}

Companion script for \`${DECK}\`. The same text is in each slide's speaker notes (PowerPoint › Presenter View).

**Estimated speaking time: ${mmss(total)}** (about 130 words per minute, plus a few seconds per slide change), plus questions. ${FULL ? "Detailed (technical) version; the main 10-minute talk is MPC_presentation_speech.md." : "Main talk; the detailed technical deck and its script are MPC_SS_vs_IO_presentation_detailed.pptx / MPC_presentation_speech_detailed.md."}

| Slides | Speaker | Time |
|---|---|---|
${blocks.map((b) => `| ${b.from === b.to ? b.from : `${b.from}–${b.to}`} | ${b.who} | ${mmss(b.sec)} |`).join("\n")}

Totals: ${Object.entries(per).map(([w, s]) => `${w} ${mmss(s)}`).join(" · ")}

Delivery tips: numbers are already rounded the way they should be said; pause briefly at each hand-over line; on chart slides, point to the curve as its colour is named.

---
`;
let t = 0;
S.slides.forEach((x, i) => {
  md += `\n## Slide ${i + 1} – ${x.title}\n\n*${x.who} · ~${x.sec} s · starts at ${mmss(t)}*\n\n${x.text.trim()}\n`;
  t += x.sec;
});
md += `\n---\n\n## Likely questions (for rehearsal)\n`;
S.qa.forEach((q, i) => { md += `\n**Q${i + 1}. ${q.q}**\n\n${q.a}\n`; });
fs.writeFileSync(OUT, md, "utf8");
const words = S.slides.reduce((a, x) => a + x.text.trim().split(/\s+/).length, 0);
console.log("wrote", OUT, "| words:", words, "| est.", mmss(total), "| at 130 wpm:", mmss(Math.round(words / 130 * 60)));
