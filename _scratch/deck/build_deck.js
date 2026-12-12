// Builds the MPC comparison deck from deck_data.json (produced by mx_deck_experiments.m).
//   NODE_PATH=<dir with pptxgenjs>/node_modules node build_deck.js <out.pptx> <apply_theme.js>
const fs = require("fs");
const path = require("path");
const pptxgen = require("pptxgenjs");

const OUT = process.argv[2] || path.join(__dirname, "..", "..", "MPC_SS_vs_IO_presentation.pptx");
const APPLY = process.argv[3];
const D = JSON.parse(fs.readFileSync(path.join(__dirname, "deck_data.json"), "utf8"));
const L = D.lab, P = D.prj;

// ------------------------------------------------------------------ theme
const THEME = {
  name: "MPC Control",
  headFontFace: "Cambria",
  bodyFontFace: "Calibri",
  colors: {
    dk1: "15232D", lt1: "FFFFFF", dk2: "264653", lt2: "EEF3F4",
    accent1: "2A9D8F", accent2: "E76F51", accent3: "E9A23B",
    accent4: "264653", accent5: "8D99AE", accent6: "C0392B",
    hlink: "2A9D8F", folHlink: "264653",
  },
};
const HX = THEME.colors;
// method colours (hex, used in charts and chips)
const M = {
  ref: "8D99AE", lim: "C0392B",
  ss: "2A9D8F", qp: "264653", gpc: "E76F51", sat: "E9A23B", repo: "7B5EA7", qp80: "A3B1BA",
};

const pres = new pptxgen();
pres.layout = "LAYOUT_WIDE"; // 13.333 x 7.5
pres.theme = { headFontFace: THEME.headFontFace, bodyFontFace: THEME.bodyFontFace };
pres.title = "Model Predictive Control: state-space vs input-output";
pres.author = "Gavril Emil-Constantin, Minea Eduard-Constantin";
pres.subject = "Modelling and Predictive Control - laboratory and project";
const C = pres.SchemeColor;
const W = 13.333;

// ------------------------------------------------------------------ layouts
pres.defineSlideMaster({
  title: "DARK_TITLE",
  background: { color: C.text1 },
  objects: [
    { placeholder: { options: { name: "title", type: "title", x: 0.8, y: 1.55, w: 11.7, h: 1.7, fontSize: 40, bold: true, color: C.background1, valign: "bottom", align: "left", margin: 0 }, text: "" } },
    { placeholder: { options: { name: "body", type: "body", x: 0.8, y: 3.4, w: 11.7, h: 0.9, fontSize: 20, color: C.accent1, valign: "top", margin: 0 }, text: "" } },
  ],
});
pres.defineSlideMaster({
  title: "SECTION",
  background: { color: C.text1 },
  objects: [
    { placeholder: { options: { name: "title", type: "title", x: 2.35, y: 2.75, w: 10.2, h: 1.1, fontSize: 40, bold: true, color: C.background1, valign: "middle", align: "left", margin: 0 }, text: "" } },
    { placeholder: { options: { name: "body", type: "body", x: 2.35, y: 3.9, w: 10.2, h: 1.0, fontSize: 18, color: C.accent5, valign: "top", margin: 0 }, text: "" } },
  ],
  slideNumber: { x: 12.35, y: 6.95, w: 0.6, h: 0.35, fontSize: 10, color: C.accent5, align: "right" },
});
pres.defineSlideMaster({
  title: "CONTENT",
  background: { color: C.background1 },
  margin: [0.5, 0.6, 0.7, 0.6],
  objects: [
    { placeholder: { options: { name: "title", type: "title", x: 0.6, y: 0.3, w: 12.1, h: 0.85, fontSize: 30, bold: true, color: C.text1, valign: "middle", align: "left", margin: 0 }, text: "" } },
    { text: { text: "Gavril E.-C. · Minea E.-C.  |  MPC: state-space vs input–output  |  TUIASI · MLRC II", options: { x: 0.6, y: 7.0, w: 9.0, h: 0.3, fontSize: 10, color: C.accent5, margin: 0 } } },
  ],
  slideNumber: { x: 12.35, y: 6.95, w: 0.6, h: 0.35, fontSize: 10, color: C.accent5, align: "right" },
});

// ------------------------------------------------------------------ helpers
const f = (v, d = 2) => (v === null || v === undefined || Number.isNaN(v) ? "–" : Number(v).toFixed(d));
const g = (v, d = 3) => (v === null || v === undefined ? "–" : Number(Number(v).toPrecision(d)).toString());
const arr = (a) => (Array.isArray(a) ? a : [a]);
const flat = (a) => (Array.isArray(a) ? a.flat(Infinity) : [a]);
const segs = (r) => arr(r.seg);
const ts = (r, i = 0) => (segs(r)[i].ts === null ? "> 15" : f(segs(r)[i].ts, 2));

let curSection = "";
// SPEECH=full → ~26 min script (speech.js); default → 10–12 min script (speech_short.js)
const SPEECH = require(typeof SPEECH_FILE !== "undefined" ? SPEECH_FILE : process.env.SPEECH === "full" ? "./speech.js" : "./speech_short.js");
SPEECH.slides.forEach((x) => { if (!x.sec) x.sec = Math.round(x.text.trim().split(/\s+/).length / 130 * 60 + 3); });
let slideNo = 0;
function slide(master, section) {
  if (section && section !== curSection) { pres.addSection({ title: section }); curSection = section; }
  const sl = pres.addSlide({ masterName: master, sectionTitle: curSection });
  const sp = SPEECH.slides[slideNo++];
  const orig = sl.addNotes.bind(sl);
  // speaker notes = the spoken script (speaker + timing first); the original analytic note follows as background
  sl.addNotes = (bg) => orig(sp
    ? `SPEAKER: ${sp.who}   ·   ~${sp.sec} s\n\n${sp.text.trim()}${bg ? `\n\n— Background —\n${bg}` : ""}`
    : bg);
  return sl;
}
function title(s, t) { s.addText(autoRuns(t) || t, { placeholder: "title" }); }

function autoRuns(str, base = {}) {
  if (typeof str !== "string" || /src\/|_scratch|\.json|\.md\b|\.m\b/.test(str) || !/_|\^\{/.test(str)) return null;
  const lines = str.split("\n");
  const out = [];
  lines.forEach((ln, i) => {
    const r = eqRuns(ln.replace(/_(?!\{)([A-Za-z0-9]+)/g, "_{$1}"), base);
    if (!r.length) r.push({ text: "", options: Object.assign({}, base) });
    if (i < lines.length - 1) r[r.length - 1].options = Object.assign({}, r[r.length - 1].options, { breakLine: true });
    out.push(...r);
  });
  return out;
}
function T(s, text, o) {
  const r = autoRuns(text);
  s.addText(r || text, Object.assign({ isTextBox: true, fontSize: 16, color: C.text1, margin: 0, valign: "top" }, o));
}
function sci(v, d = 2) {
  if (Math.abs(v) >= 1e-2 || v === 0) return f(v, 2);
  const e = Math.floor(Math.log10(Math.abs(v)));
  const sup = String(e).replace("-", "⁻").replace(/[0-9]/g, (c) => "⁰¹²³⁴⁵⁶⁷⁸⁹"[+c]);
  return (v / 10 ** e).toFixed(d - 1).replace("-", "−") + "·10" + sup;
}

// rich equation text: ^{..} superscript, _{..} subscript
function eqRuns(str, base = {}) {
  const runs = [];
  const re = /(\^\{[^}]*\}|_\{[^}]*\})/g;
  let last = 0, m;
  while ((m = re.exec(str))) {
    if (m.index > last) runs.push({ text: str.slice(last, m.index), options: Object.assign({}, base) });
    const inner = m[0].slice(2, -1);
    runs.push({ text: inner, options: Object.assign({}, base, m[0][0] === "^" ? { superscript: true } : { subscript: true }) });
    last = m.index + m[0].length;
  }
  if (last < str.length) runs.push({ text: str.slice(last), options: Object.assign({}, base) });
  return runs;
}
function eqLines(lines, base = {}) {
  base = Object.assign({ paraSpaceAfter: 6 }, base);
  const runs = [];
  lines.forEach((ln, i) => {
    const r = eqRuns(ln, base);
    if (i < lines.length - 1) r[r.length - 1].options.breakLine = true;
    runs.push(...r);
  });
  return runs;
}

function card(s, x, y, w, h, fill = C.background2, name) {
  s.addShape(pres.shapes.ROUNDED_RECTANGLE, { x, y, w, h, fill: { color: fill }, line: { color: fill, width: 0 }, rectRadius: 0.12, objectName: name || "card" });
}
function chip(s, x, y, color, label, w) {
  const ww = w || Math.max(1.0, 0.13 * label.length + 0.45);
  s.addShape(pres.shapes.ROUNDED_RECTANGLE, { x, y, w: ww, h: 0.36, fill: { color }, line: { color, width: 0 }, rectRadius: 0.18, objectName: "chip " + label });
  s.addText(label, { isTextBox: true, x, y, w: ww, h: 0.36, fontSize: 12, bold: true, color: "FFFFFF", align: "center", valign: "middle", margin: 0 });
  return ww;
}
function badge(s, x, y, d, color, txt, fs = 16) {
  s.addShape(pres.shapes.OVAL, { x, y, w: d, h: d, fill: { color }, line: { color, width: 0 }, objectName: "badge " + txt });
  s.addText(txt, { isTextBox: true, x, y, w: d, h: d, fontSize: fs, bold: true, color: "FFFFFF", align: "center", valign: "middle", margin: 0 });
}
function stat(s, x, y, w, value, label, color, vfs = 34) {
  T(s, value, { x, y, w, h: 0.65, fontSize: vfs, bold: true, color, fontFace: "Cambria", valign: "bottom" });
  T(s, label, { x, y: y + 0.7, w, h: 0.7, fontSize: 13, color: C.text2 });
}
function bullets(s, items, o) {
  const runs = items.map((it, i) => {
    const r = typeof it === "string" ? { text: it, options: {} } : it;
    const po = Object.assign({ bullet: { indent: 16 }, paraSpaceAfter: 6 }, r.options);
    const sub = autoRuns(r.text) || [{ text: r.text, options: {} }];
    sub.forEach((q, k) => { q.options = Object.assign({}, k === 0 ? po : {}, q.options); });
    if (i < items.length - 1) sub[sub.length - 1].options.breakLine = true;
    return sub;
  }).flat();
  s.addText(runs, Object.assign({ isTextBox: true, fontSize: 16, color: C.text1, margin: 0, valign: "top" }, o));
}

// time-series chart (scatter with lines)
function tsChart(s, o) {
  const step = o.step || 1;
  const pick = (a) => a.filter((_, i) => i % step === 0 || i === a.length - 1);
  let t = o.t, sers = o.series;
  if (o.window) {
    const idx = t.map((v, i) => (v >= o.window[0] - 1e-9 && v <= o.window[1] + 1e-9 ? i : -1)).filter((i) => i >= 0);
    t = idx.map((i) => t[i]);
    sers = sers.map((q) => Object.assign({}, q, { values: idx.map((i) => q.values[i]) }));
  }
  const data = [{ name: "t", values: pick(t).map((v) => +v.toFixed(4)) }].concat(
    sers.map((q) => ({ name: q.name, values: pick(q.values).map((v) => +Number(v).toPrecision(6)) }))
  );
  const opts = {
    x: o.x, y: o.y, w: o.w, h: o.h,
    chartColors: sers.map((q) => q.color),
    lineSize: 2, lineDataSymbol: "none",
    showLegend: o.legend !== false, legendPos: "t", legendFontSize: 11, legendFontFace: "+mn-lt", legendColor: HX.dk1,
    showTitle: !!o.title, title: o.title, titleFontSize: 13, titleColor: HX.dk1, titleFontFace: "+mn-lt",
    showCatAxisTitle: true, catAxisTitle: o.xTitle || "Time [s]", catAxisTitleFontSize: 11, catAxisTitleColor: "5B6B75", catAxisTitleFontFace: "+mn-lt",
    showValAxisTitle: true, valAxisTitle: o.yTitle, valAxisTitleFontSize: 11, valAxisTitleColor: "5B6B75", valAxisTitleFontFace: "+mn-lt",
    catAxisLabelColor: "5B6B75", valAxisLabelColor: "5B6B75", catAxisLabelFontSize: 10, valAxisLabelFontSize: 10,
    catAxisLabelFontFace: "+mn-lt", valAxisLabelFontFace: "+mn-lt",
    valGridLine: { color: "DDE4E8", size: 0.5 }, catGridLine: { style: "none" },
    catAxisLineColor: "B8C4CB", valAxisLineShow: false, catAxisLabelPos: "low",
    catAxisMinVal: o.window ? o.window[0] : 0, catAxisMaxVal: o.window ? o.window[1] : t[t.length - 1],
  };
  if (o.xMajor) opts.catAxisMajorUnit = o.xMajor;
  if (o.autoY) {
    const all = sers.flatMap((q) => q.values);
    const lo = Math.min(...all), hi = Math.max(...all), pad = (hi - lo) * 0.15 || 1;
    opts.valAxisMinVal = +(lo - pad).toPrecision(3); opts.valAxisMaxVal = +(hi + pad).toPrecision(3);
  }
  if (o.yMin !== undefined) opts.valAxisMinVal = o.yMin;
  if (o.yMax !== undefined) opts.valAxisMaxVal = o.yMax;
  if (o.yMajor) opts.valAxisMajorUnit = o.yMajor;
  if (opts.valAxisMinVal !== undefined && opts.valAxisMinVal < 0) opts.valAxisCrossesAt = opts.valAxisMinVal;
  s.addChart(pres.charts.SCATTER, data, opts);
}
function barChart(s, o) {
  const opts = {
    x: o.x, y: o.y, w: o.w, h: o.h, barDir: o.dir || "col",
    chartColors: o.colors, showLegend: false,
    showTitle: !!o.title, title: o.title, titleFontSize: 13, titleColor: HX.dk1, titleFontFace: "+mn-lt",
    showValue: true, dataLabelPosition: "outEnd", dataLabelFontSize: 11, dataLabelColor: HX.dk1, dataLabelFontFace: "+mn-lt",
    dataLabelFormatCode: o.fmt || "General",
    catAxisLabelColor: "5B6B75", valAxisLabelColor: "5B6B75", catAxisLabelFontSize: 11, valAxisLabelFontSize: 10,
    catAxisLabelFontFace: "+mn-lt", valAxisLabelFontFace: "+mn-lt",
    valGridLine: { color: "DDE4E8", size: 0.5 }, catGridLine: { style: "none" },
    catAxisLineColor: "B8C4CB", valAxisLineShow: false,
    showValAxisTitle: !!o.yTitle, valAxisTitle: o.yTitle, valAxisTitleFontSize: 11, valAxisTitleColor: "5B6B75", valAxisTitleFontFace: "+mn-lt",
  };
  if (o.log) { opts.valAxisLogScaleBase = 10; opts.valAxisCrossesAt = o.yMin; }
  if (o.yMin !== undefined) opts.valAxisMinVal = o.yMin;
  if (o.yMax !== undefined) opts.valAxisMaxVal = o.yMax;
  s.addChart(pres.charts.BAR, [{ name: o.name || "value", labels: o.labels, values: o.values }], opts);
}
function table(s, rows, o) {
  const hdr = rows[0].map((h) => ({ text: autoRuns(h) || h, options: { bold: true, color: "FFFFFF", fill: { color: HX.dk1 }, fontSize: o.hfs || 13, align: "center", valign: "middle" } }));
  const body = rows.slice(1).map((r, i) => r.map((c, j) => {
    const cell = typeof c === "object" && c !== null && c.text !== undefined ? c : { text: autoRuns(String(c)) || String(c) };
    cell.options = Object.assign({ fontSize: o.fs || 13, color: HX.dk1, fill: { color: i % 2 ? "FFFFFF" : "F3F7F8" }, align: j === 0 ? "left" : "center", valign: "middle" }, cell.options || {});
    return cell;
  }));
  s.addTable([hdr].concat(body), Object.assign({ rowH: o.rowH, border: { type: "solid", pt: 0.5, color: "D5DEE3" }, margin: [3, 6, 3, 6], autoPage: false }, o.pos));
}
const lim = (n, v) => new Array(n).fill(v);

// ------------------------------------------------------------------ derived numbers
const labT = L.ss_unc_ref.t, prjT = P.io_ref.t;
const n = (a) => a.length;
const gpcLabS1 = f(L.io_json.S1, 4), gpcPrjS1 = f(P.io_ref.S1, 4);
const K1lab = flat(L.ss_unc_ref.K1), K1prjRepo = flat(P.ss_unc_ref.K1), K1prjT = flat(P.sst_unc_ref.K1);
const uInfPrj = flat(P.ss_unc_ref.uInf);

// step responses (model validation) computed from the exported discrete models
function stepSS(model, nSteps) {
  const Ad = model.Ad, Bd = flat(model.Bd), Cc = flat(model.C);
  const nx = Bd.length; let x = new Array(nx).fill(0); const y = [];
  for (let k = 0; k < nSteps; k++) {
    y.push(Cc.reduce((a, c, i) => a + c * x[i], 0));
    const xn = new Array(nx).fill(0);
    for (let i = 0; i < nx; i++) { for (let j = 0; j < nx; j++) xn[i] += (nx === 1 ? Ad : Ad[i][j]) * x[j]; xn[i] += Bd[i]; }
    x = xn;
  }
  return y;
}
function stepIO(model, nSteps) {
  const A = flat(model.Aio), B = flat(model.Bio), d = model.d; const y = [];
  for (let k = 0; k < nSteps; k++) {
    let v = 0;
    for (let i = 1; i < A.length; i++) v -= A[i] * (k - i >= 0 ? y[k - i] : 0);
    for (let i = 0; i < B.length; i++) v += B[i] * (k - d - 1 - i >= 0 ? 1 : 0);
    y.push(v);
  }
  return y;
}

// ================================================================== SLIDES
// 1 ---------------------------------------------------------------- title
{
  const s = slide("DARK_TITLE", "Introduction");
  s.addText("Model Predictive Control of a DC Motor and a Vehicle Drivetrain", { placeholder: "title" });
  s.addText("State-space MPC vs input–output MPC (GPC): design, implementation and comparison", { placeholder: "body" });
  T(s, "Gavril Emil-Constantin  ·  Minea Eduard-Constantin", { x: 0.8, y: 4.55, w: 11.7, h: 0.5, fontSize: 20, bold: true, color: C.background1 });
  T(s, [
    { text: "Gheorghe Asachi Technical University of Iași · Faculty of Automatic Control and Computer Engineering", options: { breakLine: true } },
    { text: "Master programme Machine Learning, Robotics and Control · Year II · Modelling and Predictive Control", options: { breakLine: true } },
    { text: "Coordinator: Assoc. prof. dr. eng. Anca Maxim  ·  Iași, December 2026" },
  ], { x: 0.8, y: 5.15, w: 11.7, h: 1.1, fontSize: 14, color: C.accent5 });
  // prediction-horizon motif
  const xs = [9.2, 9.65, 10.1, 10.55, 11.0, 11.45, 11.9, 12.35];
  const ys = [1.15, 0.95, 0.82, 0.74, 0.70, 0.68, 0.67, 0.67];
  xs.forEach((x, i) => s.addShape(pres.shapes.OVAL, { x, y: ys[i], w: 0.16, h: 0.16, fill: { color: i < 3 ? HX.accent5 : HX.accent1 }, line: { color: i < 3 ? HX.accent5 : HX.accent1, width: 0 }, objectName: "horizon dot" }));
  s.addNotes("Opening. We present the two predictive control structures required by the course – one designed from the state-space model and one from the input–output (CARIMA) model – applied to both the laboratory plant (DC motor) and the project plant (vehicle drivetrain). All results in the deck were regenerated from the repository code and JSON configurations with a single MATLAB script (_scratch/deck/mx_deck_experiments.m).");
}

// 2 ---------------------------------------------------------------- study matrix
{
  const s = slide("CONTENT", "Introduction");
  title(s, "Three controllers × two plants");
  const cols = [
    { k: "SS-MPC", c: M.ss, d: "State-space, unconstrained\nexplicit gain K = −G⁻¹F" },
    { k: "SS-MPC + QP", c: M.qp, d: "State-space, constrained\nquadprog at every sample" },
    { k: "I/O-MPC (GPC)", c: M.gpc, d: "CARIMA model, Diophantine\nequations, RST control law" },
  ];
  const x0 = 2.75, cw = 3.25, gap = 0.2;
  cols.forEach((col, i) => {
    const x = x0 + i * (cw + gap);
    chip(s, x, 1.45, col.c, col.k, cw);
    T(s, col.d, { x, y: 1.9, w: cw, h: 0.6, fontSize: 12, color: C.text2, align: "center" });
  });
  const rows = [
    { k: "Laboratory", sub: "DC motor · Ts = 0.02 s\noutput: rotor speed ω", cells: [
      "N = 3 · Q = P = diag(0, 10) · R = 0.2", "same weights · |u| ≤ 15 V", "hp = hc = 3 · λ = 0.8\nD = 1 − z⁻¹"] },
    { k: "Project", sub: "Drivetrain · Ts = 0.01 s\noutput: wheel speed ω_w", cells: [
      "repo: N = 10, Q on θ only\nre-tuned: N = 100, Q on ω_w = 100", "repo |u| ≤ 80 N·m\ntheme 0 ≤ T_e ≤ 120 N·m", "hp = hc = 100 · λ = 1\nD = 1 − z⁻¹"] },
  ];
  rows.forEach((r, i) => {
    const y = 2.65 + i * 2.05;
    card(s, 0.6, y, 1.95, 1.85, C.text1, "row head");
    T(s, r.k, { x: 0.75, y: y + 0.25, w: 1.7, h: 0.4, fontSize: 17, bold: true, color: C.background1 });
    T(s, r.sub, { x: 0.75, y: y + 0.75, w: 1.75, h: 0.9, fontSize: 11, color: C.accent5 });
    r.cells.forEach((c, j) => {
      const x = x0 + j * (cw + gap);
      card(s, x, y, cw, 1.85);
      T(s, c, { x: x + 0.2, y: y + 0.2, w: cw - 0.4, h: 1.45, fontSize: 14, valign: "middle" });
    });
  });
  T(s, "Constraints are enforced only by the state-space controller; the I/O controller is analysed unconstrained and with plain actuator clipping.", { x: 0.6, y: 6.75, w: 12.1, h: 0.3, fontSize: 12, italic: true, color: C.text2 });
  s.addNotes("The study is a 2×3 grid. Columns are the three controllers we implemented: state-space MPC with the analytical gain, the same controller solved as a quadratic program with input and output constraints, and the input–output predictive controller (GPC) obtained from the Diophantine equations and implemented in RST form. Rows are the two plants. Constraints were required only for the state-space design, so for the I/O controller we additionally show what happens with simple saturation of the actuator.");
}

// 3 ---------------------------------------------------------------- key findings
{
  const s = slide("CONTENT", "Introduction");
  title(s, "Key findings at a glance");
  const items = [
    { v: "200 V → 15 V", c: M.qp, h: "Constraints work", d: `The QP keeps the DC-motor voltage inside ±15 V; the unconstrained SS-MPC asks for ${f(L.ss_unc_ref.umax_abs, 0)} V on a reference step.` },
    { v: "0 offset", c: M.gpc, h: "GPC is offset-free", d: `D = 1 − z⁻¹ gives S(1) = T(1): no steady-state error under input disturbances, while SS-MPC keeps ${f(segs(L.rob_dist_ss)[0].ess, 2)} rad/s (lab) and ${f(segs(P.rob_dist_sst)[0].ess, 2)} rad/s (project).` },
    { v: `${f(segs(P.sst_unc_ref)[0].ts, 2)} s vs ${f(segs(P.io_ref)[0].ts, 2)} s`, c: M.ss, h: "Same horizon, similar speed", d: "Drivetrain settling of re-tuned SS-MPC vs GPC with a 1 s horizon; SS-MPC has less overshoot but a larger torque peak." },
    { v: "≈ 1000×", c: M.sat, h: "QP costs time", d: `A QP step takes ${f(L.ss_con_ref.tc_mean_us / 1000, 2)}–${f(P.sst_con_theme.tc_mean_us / 1000, 2)} ms in MATLAB; the explicit gain and the RST law need only a few µs.` },
  ];
  items.forEach((it, i) => {
    const x = 0.6 + (i % 2) * 6.15, y = 1.5 + Math.floor(i / 2) * 2.7;
    card(s, x, y, 5.95, 2.45);
    T(s, it.v, { x: x + 0.3, y: y + 0.25, w: 5.4, h: 0.75, fontSize: 32, bold: true, color: it.c, fontFace: "Cambria", valign: "middle" });
    T(s, it.h, { x: x + 0.3, y: y + 1.05, w: 5.4, h: 0.35, fontSize: 16, bold: true });
    T(s, it.d, { x: x + 0.3, y: y + 1.45, w: 5.4, h: 0.9, fontSize: 13, color: C.text2 });
  });
  s.addNotes("Four messages to keep in mind. (1) Without constraints the state-space controller is far too aggressive for the physical actuator; the QP formulation fixes that. (2) The GPC controller contains an integrator through the CARIMA noise model, so it rejects constant disturbances and model errors; our SS-MPC relies on an exact steady-state target and therefore keeps an offset. (3) With comparable horizons the two families reach similar speed on the drivetrain. (4) The price of explicit constraint handling is computation: about a millisecond per sample for the QP versus microseconds for a precomputed linear law.");
}

// 4 ---------------------------------------------------------------- section: plants
function section(num, t, sub, sec, notes) {
  const s = slide("SECTION", sec);
  badge(s, 0.95, 2.85, 1.0, HX.accent1, String(num), 30);
  s.addText(t, { placeholder: "title" });
  s.addText(sub, { placeholder: "body" });
  s.addNotes(notes);
}
section(1, "Plants and models", "DC motor (laboratory) and two-mass drivetrain (project) · state-space and I/O routes", "Plants and models",
  "First we describe the two processes and the two model representations used by the controllers.");

// 5 ---------------------------------------------------------------- DC motor
{
  const s = slide("CONTENT", "Plants and models");
  title(s, "Laboratory plant: armature-controlled DC motor");
  card(s, 0.6, 1.45, 6.2, 5.3);
  T(s, "Model", { x: 0.9, y: 1.65, w: 5.6, h: 0.4, fontSize: 18, bold: true, color: C.accent1 });
  T(s, eqLines([
    "L di_{a}/dt = e_{a} − R i_{a} − K_{b} ω",
    "J dω/dt = K i_{a} − B ω      (T_{l} = 0)",
    "x = [i_{a}  ω]^{T},   u = e_{a},   y = ω",
  ], { fontFace: "Cambria", fontSize: 17 }), { x: 0.9, y: 2.1, w: 5.7, h: 1.3 });
  T(s, "I/O route (ZOH, Ts = 0.02 s, d = 0)", { x: 0.9, y: 3.55, w: 5.6, h: 0.35, fontSize: 15, bold: true });
  const A = flat(L.model.Aio), B = flat(L.model.Bio);
  T(s, eqLines([
    `A(z^{-1}) = 1 − ${f(-A[1], 4)} z^{-1} + ${f(A[2], 4)} z^{-2}`,
    `B(z^{-1}) = ${f(B[0], 4)} + ${f(B[1], 4)} z^{-1}`,
  ], { fontFace: "Cambria", fontSize: 16 }), { x: 0.9, y: 3.95, w: 5.7, h: 0.8 });
  T(s, "R = 4.67 Ω · L = 0.17 H · K = K_b = 0.0147 · B = 4.73·10⁻⁵ · J = 4.26·10⁻⁵", { x: 0.9, y: 4.95, w: 5.7, h: 0.6, fontSize: 13, color: C.text2 });
  T(s, "Constraints: −15 ≤ e_a ≤ 15 V,  −500 ≤ ω ≤ 500 rad/s", { x: 0.9, y: 5.6, w: 5.7, h: 0.6, fontSize: 13, color: C.text2 });
  const e = L.model.eigA.map((r) => r[0]);
  stat(s, 7.2, 1.5, 2.7, f(e[0], 1) + " / " + f(e[1], 2), "continuous poles [s⁻¹] – fast electrical, slow mechanical", M.qp, 28);
  stat(s, 10.1, 1.5, 2.7, f(L.model.dcgain, 1), "DC gain [rad/s per V]", M.ss, 28);
  stat(s, 7.2, 3.15, 2.7, "2 / 2", "rank ctrb(A_d,B_d) / rank obsv(A_d,C_d)", M.gpc, 28);
  stat(s, 10.1, 3.15, 2.7, f(200 / L.model.dcgain, 2) + " V", "steady-state voltage u∞ for ω = 200 rad/s", M.sat, 28);
  card(s, 7.2, 4.85, 5.5, 1.9, "F3F7F8");
  T(s, "Implication for MPC", { x: 7.45, y: 5.0, w: 5.1, h: 0.35, fontSize: 15, bold: true });
  T(s, "The fast current pole (≈ 38 ms) lets the controller move ω within a few samples – but only by applying voltages far above the ±15 V limit.", { x: 7.45, y: 5.4, w: 5.1, h: 1.25, fontSize: 14, color: C.text2 });
  s.addNotes("The DC motor is a second-order, well-damped plant with a fast electrical pole and a slow mechanical pole. Both state-space and transfer-function forms come from the same parameters; after zero-order-hold discretisation at 20 ms we get a second-order A polynomial, a two-coefficient B polynomial and no extra dead time. The system is fully controllable and observable. Steady-state voltages are small (about 6 V for 200 rad/s), so all references are feasible; the issue is the transient voltage demanded by an aggressive controller.");
}

// 6 ---------------------------------------------------------------- drivetrain
{
  const s = slide("CONTENT", "Plants and models");
  title(s, "Project plant: two-mass vehicle drivetrain");
  card(s, 0.6, 1.45, 6.2, 5.3);
  T(s, "Model (engaged clutch, linear air drag)", { x: 0.9, y: 1.65, w: 5.6, h: 0.4, fontSize: 18, bold: true, color: C.accent1 });
  T(s, eqLines([
    "J_{eg} ω̇_{e} = T_{e} − b_{e} ω_{e} − T_{f} / i_{tot}",
    "T_{f} = b_{f}(ω_{e}/i_{tot} − ω_{w}) + k_{f} θ",
    "J_{v} ω̇_{w} = T_{f} − b_{a} ω_{w}",
    "x = [ω_{e}  ω_{w}  θ]^{T},  θ = ∫(ω_{e}/i_{tot} − ω_{w}),  u = T_{e},  y = ω_{w}",
  ], { fontFace: "Cambria", fontSize: 16 }), { x: 0.9, y: 2.1, w: 5.75, h: 1.95 });
  T(s, "J_eg = J_e + J_g / i_tot² · J_v = J_w + m_v r_w² · i_tot = i_g i_f = 13.85", { x: 0.9, y: 4.15, w: 5.7, h: 0.6, fontSize: 13, color: C.text2 });
  T(s, "I/O route: third-order A(z⁻¹), three-coefficient B(z⁻¹), d = 0 (Ts = 0.01 s)", { x: 0.9, y: 4.8, w: 5.7, h: 0.6, fontSize: 13, color: C.text2 });
  T(s, "Theme constraints: 0 ≤ T_e ≤ 120 N·m, |ΔT_e| ≤ 2.5 N·m, 62.8 ≤ ω_e ≤ 523.6, 0 ≤ ω_w ≤ 247.1 rad/s", { x: 0.9, y: 5.45, w: 5.7, h: 0.9, fontSize: 13, color: C.text2 });
  const e = P.model.eigA;
  const wn = Math.hypot(e[0][0], e[0][1]), zeta = -e[0][0] / wn;
  stat(s, 7.2, 1.5, 2.7, `${f(e[0][0], 2)} ± ${f(Math.abs(e[0][1]), 1)}j`, "torsional (shuffle) poles [s⁻¹]", M.gpc, 26);
  stat(s, 10.1, 1.5, 2.7, `${f(wn / 2 / Math.PI, 2)} Hz`, `shuffle mode · damping ζ = ${f(zeta, 3)}`, M.qp, 26);
  stat(s, 7.2, 3.15, 2.7, f(e[2][0], 3), "slow vehicle pole [s⁻¹] (τ ≈ 4 s)", M.ss, 26);
  stat(s, 10.1, 3.15, 2.7, `${f(uInfPrj[1], 1)} N·m`, "u∞ for ω_w = 50 rad/s (repo bound: 80)", M.lim, 26);
  card(s, 7.2, 4.85, 5.5, 1.9, "F3F7F8");
  T(s, "Implication for MPC", { x: 7.45, y: 5.0, w: 5.1, h: 0.35, fontSize: 15, bold: true });
  T(s, "A lightly damped resonance on top of a 4 s time constant: short horizons see almost nothing of the slow dynamics, and steady torque already uses most of the actuator range.", { x: 7.45, y: 5.4, w: 5.1, h: 1.25, fontSize: 14, color: C.text2 });
  s.addNotes("The drivetrain is the classic two-inertia model: engine plus gearbox on one side, wheels plus vehicle mass on the other, coupled by a flexible shaft. The states are engine speed, wheel speed and the axle wrap angle. The plant has a lightly damped torsional mode around 2.4 Hz – the driveline shuffle – and a slow real pole with a 4-second time constant. Holding 50 rad/s at the wheel needs 113.6 N·m of engine torque, which is inside the theme limit of 120 N·m but outside the ±80 N·m bound written in the repository JSON; this matters for the constrained results later.");
}

// 7 ---------------------------------------------------------------- model validation
{
  const s = slide("CONTENT", "Plants and models");
  title(s, "Both model routes describe the same plant");
  const nl = 50, np = 500;
  const tl = [...Array(nl).keys()].map((k) => k * 0.02), tp = [...Array(np).keys()].map((k) => k * 0.01);
  tsChart(s, { x: 0.6, y: 1.4, w: 6.0, h: 4.4, t: tl, title: "DC motor – unit step in armature voltage", yTitle: "Speed [rad/s]",
    series: [{ name: "State-space (Ad, Bd, Cd)", values: stepSS(L.model, nl), color: M.qp }, { name: "I/O  A(z⁻¹), B(z⁻¹)", values: stepIO(L.model, nl), color: M.gpc }] });
  tsChart(s, { x: 6.75, y: 1.4, w: 6.0, h: 4.4, t: tp, title: "Drivetrain – unit step in engine torque", yTitle: "Wheel speed [rad/s]",
    series: [{ name: "State-space (Ad, Bd, Cd)", values: stepSS(P.model, np), color: M.qp }, { name: "I/O  A(z⁻¹), B(z⁻¹)", values: stepIO(P.model, np), color: M.gpc }] });
  card(s, 0.6, 6.0, 12.1, 0.8, "F3F7F8");
  T(s, [
    { text: "Max. difference between the two discrete step responses: ", options: {} },
    { text: `${g(L.model.ss_vs_io_maxdiff, 2)} (lab)  ·  ${g(P.model.ss_vs_io_maxdiff, 2)} (project)`, options: { bold: true, color: C.accent1 } },
    { text: "  → any SS vs I/O difference later comes from the controller, not from the model.", options: {} },
  ], { x: 0.85, y: 6.1, w: 11.7, h: 0.6, fontSize: 14, valign: "middle" });
  s.addNotes("Model validation, as required in stage 1. We simulate the discrete state-space model and the discrete transfer function obtained independently from the JSON expressions. The curves are indistinguishable; the numerical difference is at machine precision. For the drivetrain the oscillation from the shuffle mode is clearly visible in the first second. This guarantees a fair comparison: both controller families are designed from exactly the same plant.");
}

// 8 ---------------------------------------------------------------- section methods
section(2, "Predictive control methods", "Prediction model · cost · optimisation · receding horizon", "Methods",
  "Next, the three controller formulations as implemented in src/helpers.");

// 9 ---------------------------------------------------------------- SS-MPC
{
  const s = slide("CONTENT", "Methods");
  title(s, "State-space MPC: from prediction to an explicit gain");
  const steps = [
    { h: "Predict", e: ["X = Φ x(k) + Γ U", "Φ = [A_{d}; …; A_{d}^{N}],  Γ lower-triangular A_{d}^{i−j}B_{d}"] },
    { h: "Cost", e: ["V = Σ x_{i}^{T}Q x_{i} + x_{N}^{T}P x_{N} + Σ u_{i}^{T}R u_{i}", "G = 2(Ψ + Γ^{T}ΩΓ),  F = 2Γ^{T}ΩΦ"] },
    { h: "Target", e: ["[I−A_{d}  −B_{d}; C_{d}  0] [x_{∞}; u_{∞}] = [0; r]", "re-solved at each set-point change"] },
    { h: "Control", e: ["U* = U_{∞} − G^{−1}F (x − x_{∞})", "u(k) = u_{∞} + K_{1}(x − x_{∞})  (first row)"] },
  ];
  steps.forEach((st, i) => {
    const x = 0.6 + i * 3.08;
    card(s, x, 1.5, 2.9, 2.9);
    badge(s, x + 0.2, 1.68, 0.5, HX.accent1, String(i + 1), 16);
    T(s, st.h, { x: x + 0.85, y: 1.72, w: 1.9, h: 0.42, fontSize: 18, bold: true, valign: "middle" });
    T(s, eqLines(st.e, { fontFace: "Cambria", fontSize: 15, paraSpaceAfter: 10 }), { x: x + 0.2, y: 2.35, w: 2.55, h: 1.95 });
    if (i < 3) s.addShape(pres.shapes.CHEVRON, { x: x + 2.93, y: 2.75, w: 0.13, h: 0.26, fill: { color: HX.accent5 }, line: { color: HX.accent5, width: 0 }, objectName: "arrow" });
  });
  table(s, [
    ["", "N", "Q", "P", "R", "K₁ (first-move gain)", "ρ(A_d + B_d K₁)"],
    ["DC motor", "3", "diag(0, 10)", "diag(0, 10)", "0.2", `[${f(K1lab[0], 2)}  ${f(K1lab[1], 3)}]`, f(L.ss_unc_ref.cl_rho, 3)],
    ["Drivetrain (repo)", "10", "diag(0, 0, 10⁻³)", "diag(0, 0, 10⁻³)", "0.2", `[${sci(K1prjRepo[0])}  ${sci(K1prjRepo[1])}  ${sci(K1prjRepo[2])}]`, f(P.ss_unc_ref.cl_rho, 5)],
    ["Drivetrain (re-tuned)", "100", "diag(0, 100, 0)", "diag(0, 100, 0)", "0.2", `[${f(K1prjT[0], 2)}  ${f(K1prjT[1], 2)}  ${f(K1prjT[2], 2)}]`, f(P.sst_unc_ref.cl_rho, 4)],
  ], { pos: { x: 0.6, y: 4.7, w: 12.1, colW: [2.3, 0.7, 1.75, 1.75, 0.7, 3.2, 1.7] }, fs: 14, hfs: 14, rowH: 0.45 });
  s.addNotes("The state-space controller follows the course derivation. Stacking the predictions gives X = Φx + ΓU; the quadratic cost in condensed form has Hessian G and linear term F. Reference tracking is done in deviation variables around a steady-state target obtained by solving the equilibrium equations for each set-point. Without constraints the optimum is linear, so we only need the first row of −G⁻¹F. The table shows the actual gains: note that the repository weights for the drivetrain penalise only the axle wrap with 10⁻³, which produces a gain of order 10⁻⁶ – practically zero – and a closed-loop spectral radius equal to the open-loop slow pole. This is why we also report a re-tuned version that penalises the wheel speed.");
}

// 10 ---------------------------------------------------------------- constrained
{
  const s = slide("CONTENT", "Methods");
  title(s, "Constrained SS-MPC: one quadratic program per sample");
  card(s, 0.6, 1.45, 6.4, 5.3);
  T(s, "Formulation (absolute input variables)", { x: 0.9, y: 1.65, w: 5.9, h: 0.4, fontSize: 18, bold: true, color: C.accent1 });
  T(s, eqLines([
    "min_{U}  ½ U^{T}G U + f^{T}U",
    "f = F(x − x_{∞}) − G U_{∞}",
    "s.t.  J U ≤ c + W x",
    "J = ΥΓ + ℰ,   W = −Δ − ΥΦ",
    "u(k) = U*(1)",
  ], { fontFace: "Cambria", fontSize: 18 }), { x: 0.9, y: 2.15, w: 5.9, h: 2.5 });
  T(s, "Per-stage block M_i x_i + E_i u_i ≤ b_i stacks u_min ≤ u ≤ u_max and y_min ≤ C x ≤ y_max over the horizon (terminal block on x_N only). Solved with quadprog (interior-point).", { x: 0.9, y: 4.6, w: 5.9, h: 1.3, fontSize: 14, color: C.text2 });
  T(s, "Unconstrained optimum is recovered when no constraint is active.", { x: 0.9, y: 5.95, w: 5.9, h: 0.6, fontSize: 14, italic: true, color: C.text2 });
  card(s, 7.3, 1.45, 5.4, 5.3, "FBEDE8");
  T(s, "Implementation lesson: one coordinate system", { x: 7.55, y: 1.65, w: 5.0, h: 0.75, fontSize: 18, bold: true, color: C.accent2 });
  bullets(s, [
    "The first version optimised the deviation ΔU = U − U∞ but kept the physical bounds in c.",
    "So the QP limited the correction, not the voltage: with u∞ = 113.65 and |u| ≤ 150, the plant could receive 263.65.",
    "Fix: optimise the absolute U, shift only the linear term (−G U∞) and apply U*(1) without adding u∞.",
    "Bounds stay static and independent of the active reference (see doc/ISSUES.md).",
  ], { x: 7.55, y: 2.45, w: 5.0, h: 4.1, fontSize: 15 });
  s.addNotes("For the constrained case we solve the quadratic program at every sample. The constraint matrices follow the course: per-stage blocks for input and output limits, stacked over the horizon and substituted with the prediction model to obtain J U ≤ c + W x. An important lesson from the implementation: our first version mixed coordinate systems – the cost was written in deviations while the bounds were absolute – so a correction was bounded instead of the physical input. The current code uses absolute variables consistently, which matches the course matrices literally and keeps the bounds independent of the reference.");
}

// 11 ---------------------------------------------------------------- GPC
{
  const s = slide("CONTENT", "Methods");
  title(s, "Input–output MPC (GPC): Diophantine equations to an RST law");
  const cols = [
    { h: "CARIMA model", e: ["A(z^{-1}) y(t) = B(z^{-1}) u(t−d−1) + C(z^{-1})/D(z^{-1}) e(t)", "D(z^{-1}) = 1 − z^{-1}  → integrated noise"] },
    { h: "Two Diophantine eqs.", e: ["C = A D E_{j} + z^{−j} F_{j}", "E_{j} B = C G_{j−d} + z^{−j+d} H_{j−d}", "ŷ = G ũ + ŷ_{0}   (solved recursively)"] },
    { h: "Cost & optimum", e: ["J = Σ_{j=hi}^{hp} (ŷ − w)^{2} + λ Σ (Δu)^{2}", "ũ* = (G^{T}G + λ I)^{−1} G^{T}(w − ŷ_{0})", "only γ = first row is used"] },
    { h: "RST implementation", e: ["R D u(t) = T w(t+hp) − S y(t)", "R = C + Σ γ_{j} z^{−1}H_{j−d}", "S = Σ γ_{j} F_{j},  T = C Σ γ_{j} z^{−hp+j}"] },
  ];
  cols.forEach((st, i) => {
    const x = 0.6 + i * 3.08;
    card(s, x, 1.5, 2.9, 3.2);
    badge(s, x + 0.2, 1.68, 0.5, HX.accent2, String(i + 1), 16);
    T(s, st.h, { x: x + 0.85, y: 1.68, w: 1.95, h: 0.5, fontSize: 16, bold: true, valign: "middle" });
    T(s, eqLines(st.e, { fontFace: "Cambria", fontSize: 14 }), { x: x + 0.2, y: 2.35, w: 2.55, h: 2.25, paraSpaceAfter: 8 });
  });
  card(s, 0.6, 4.95, 5.9, 1.8, "F3F7F8");
  T(s, "Why GPC is offset-free", { x: 0.85, y: 5.1, w: 5.4, h: 0.35, fontSize: 16, bold: true });
  T(s, eqRuns(`D = 1 − z^{-1} puts an integrator in the loop; at steady state R·D = 0, so S(1)·y = T(1)·w. Our designs give S(1) = T(1) = ${gpcLabS1} (lab) and ${gpcPrjS1} (project).`, { fontSize: 14, color: HX.dk2 }), { x: 0.85, y: 5.5, w: 5.4, h: 1.2 });
  card(s, 6.8, 4.95, 5.9, 1.8, "F3F7F8");
  T(s, "Design choices", { x: 7.05, y: 5.1, w: 5.4, h: 0.35, fontSize: 16, bold: true });
  T(s, "C = 1 (no noise filter) · hi = d + 1 = 1 · hc = hp − d · each Diophantine solution is checked against the identity (residual < 10⁻⁸).", { x: 7.05, y: 5.5, w: 5.4, h: 1.2, fontSize: 14, color: C.text2 });
  s.addNotes("The input–output controller starts from the CARIMA model with D equal to the differencing operator. The two Diophantine equations split the j-step-ahead prediction into a free response and a forced response; in matrix form ŷ = G ũ + ŷ₀, where G contains step-response coefficients. Minimising tracking error plus λ times control increments gives a closed-form solution; with the receding-horizon principle only the first row γ is used, and it can be rewritten as a fixed RST polynomial controller. Because D contains an integrator, S(1) equals T(1) and the closed loop has zero steady-state error by construction.");
}

// 12 ---------------------------------------------------------------- conceptual comparison
{
  const s = slide("CONTENT", "Methods");
  title(s, "Structural differences between the two families");
  const rows = [
    ["Aspect", "State-space MPC", "Input–output MPC (GPC)"],
    ["Model", "x(k+1) = A_d x + B_d u (physical states)", "A y = z^{−d−1} B u + (C/D) e (polynomials)"],
    ["Feedback signal", "full state x (i_a, ω  or  ω_e, ω_w, θ)", "measured output y and past inputs only"],
    ["Tuning knobs", "N, Q, P, R", "hi, hp, hc, λ, C(z⁻¹)"],
    ["Offset-free mechanism", "steady-state target (x∞, u∞) – exact model needed", "integrator from D = 1 − z⁻¹ – structural"],
    ["Constraints", "natural: linear inequalities → QP", "not in the analytical law (needs QP on Δu)"],
    ["Online cost", "gain: 1 mat-vec · QP: iterative solve", "one difference equation (RST)"],
    ["Initial state", "any x₀ (e.g. regulation from [2; 100])", "assumes known past I/O (zero here)"],
  ];
  table(s, rows, { pos: { x: 0.6, y: 1.5, w: 12.1, colW: [2.6, 4.75, 4.75] }, fs: 15, hfs: 16, rowH: 0.55 });
  chip(s, 0.6, 6.45, M.ss, "SS: transparent, constraint-ready", 3.6);
  chip(s, 4.4, 6.45, M.gpc, "GPC: robust to offsets, output feedback", 4.1);
  s.addNotes("This table summarises the structural differences that explain most of the numerical results. The state-space controller needs the full state but handles constraints naturally. GPC needs only input–output data and contains integral action, but its analytical law ignores constraints. Online computation is trivial for both unconstrained laws and much heavier for the QP.");
}

// 13 ---------------------------------------------------------------- section lab
section(3, "Laboratory results – DC motor", "Ts = 0.02 s · 2 s simulations · reference 100 → 200 rad/s at t = 1 s", "Laboratory results",
  "Laboratory results. All four controllers run on the same reference unless stated otherwise.");

// 14 ---------------------------------------------------------------- lab 4 controllers
{
  const s = slide("CONTENT", "Laboratory results");
  title(s, "DC motor: four controllers on the same reference");
  const ser = [
    { name: "Reference", values: L.ss_unc_ref.w, color: M.ref },
    { name: "SS-MPC", values: L.ss_unc_ref.y, color: M.ss },
    { name: "SS-MPC + QP", values: L.ss_con_ref.y, color: M.qp },
    { name: "GPC", values: L.io_ref.y, color: M.gpc },
    { name: "GPC + saturation", values: L.io_ref_sat.y, color: M.sat },
  ];
  tsChart(s, { x: 0.6, y: 1.4, w: 6.0, h: 4.55, t: labT, series: ser, yTitle: "Speed [rad/s]", title: "Rotor speed", xMajor: 0.5 });
  const ser2 = [
    { name: "+15 V limit", values: lim(n(labT), 15), color: M.lim },
    { name: "−15 V limit", values: lim(n(labT), -15), color: M.lim },
    { name: "SS-MPC + QP", values: L.ss_con_ref.u, color: M.qp },
    { name: "GPC", values: L.io_ref.u, color: M.gpc },
    { name: "GPC + saturation", values: L.io_ref_sat.u, color: M.sat },
  ];
  tsChart(s, { x: 6.75, y: 1.4, w: 6.0, h: 4.55, t: labT, series: ser2, yMin: -20, yMax: 45, yTitle: "Voltage [V]", title: "Armature voltage (SS-MPC off-scale)", xMajor: 0.5 });
  card(s, 0.6, 6.1, 12.1, 0.75, "F3F7F8");
  T(s, [
    { text: "Peak voltage: ", options: { bold: true } },
    { text: `SS-MPC ${f(L.ss_unc_ref.umax_abs, 0)} V · GPC ${f(L.io_ref.umax_abs, 1)} V · both constrained variants 15 V. ` },
    { text: "Only the QP limits the voltage while still anticipating the bound.", options: { italic: true } },
  ], { x: 0.85, y: 6.18, w: 11.7, h: 0.6, fontSize: 14, valign: "middle" });
  s.addNotes(`Same reference for everybody: 100 rad/s, then 200 rad/s at one second. The unconstrained state-space controller is extremely fast – it settles in three samples – but requires ${f(L.ss_unc_ref.umax_abs, 0)} V, thirteen times the allowed voltage. GPC with λ = 0.8 is gentler but still needs about 40 V. Both constrained variants respect ±15 V: the QP plans with the bound over the horizon, while saturated GPC simply clips the command; on this plant both give similar settling.`);
}

// 15 ---------------------------------------------------------------- lab metrics table
{
  const s = slide("CONTENT", "Laboratory results");
  title(s, "DC motor: performance metrics (100 → 200 rad/s)");
  const r = [
    ["SS-MPC", L.ss_unc_ref, M.ss], ["SS-MPC + QP", L.ss_con_ref, M.qp], ["GPC (λ = 0.8)", L.io_ref, M.gpc], ["GPC + saturation", L.io_ref_sat, M.sat],
  ];
  const rows = [["Controller", "Overshoot [%]", "Settling 2 % [s]", "Peak |u| [V]", "Samples |u| > 15 V", "IAE", "Time / step"]];
  r.forEach(([nm, q, c]) => rows.push([
    { text: nm, options: { bold: true, color: c } }, f(segs(q)[0].os, 1), ts(q), f(q.umax_abs, 1), String(q.u_viol), f(q.IAE, 2),
    q.tc_mean_us > 100 ? `${f(q.tc_mean_us / 1000, 2)} ms` : `${f(q.tc_mean_us, 1)} µs`,
  ]));
  table(s, rows, { pos: { x: 0.6, y: 1.5, w: 12.1, colW: [2.6, 1.55, 1.75, 1.55, 1.95, 1.2, 1.5] }, fs: 16, hfs: 14, rowH: 0.55 });
  const y = 4.45;
  card(s, 0.6, y, 3.9, 2.1); card(s, 4.7, y, 3.9, 2.1); card(s, 8.8, y, 3.9, 2.1);
  T(s, "Speed vs effort", { x: 0.85, y: y + 0.2, w: 3.4, h: 0.4, fontSize: 16, bold: true, color: C.accent1 });
  T(s, `SS-MPC (R = 0.2) is almost dead-beat (ρ = ${f(L.ss_unc_ref.cl_rho, 2)}); GPC (ρ = ${f(L.io_ref.cl_rho, 2)}) trades speed for a 5× smaller voltage peak.`, { x: 0.85, y: y + 0.65, w: 3.4, h: 1.7, fontSize: 14, color: C.text2 });
  T(s, "Constraints", { x: 4.95, y: y + 0.2, w: 3.4, h: 0.4, fontSize: 16, bold: true, color: C.accent4 });
  T(s, `With ±15 V, QP and clipped GPC both settle in ~0.15–0.2 s; the QP keeps overshoot ≤ ${f(segs(L.ss_con_ref)[1].os, 1)} % and the lower IAE.`, { x: 4.95, y: y + 0.65, w: 3.4, h: 1.7, fontSize: 14, color: C.text2 });
  T(s, "Computation", { x: 9.05, y: y + 0.2, w: 3.4, h: 0.4, fontSize: 16, bold: true, color: C.accent3 });
  T(s, "Linear laws run in microseconds; the QP needs about a millisecond in MATLAB – still 20× below Ts = 20 ms.", { x: 9.05, y: y + 0.65, w: 3.4, h: 1.7, fontSize: 14, color: C.text2 });
  s.addNotes("Numbers behind the previous chart. Overshoot and settling are measured on the first step; the second step is identical for the linear controllers. IAE is the integral of absolute tracking error over the full run. Computation times are MATLAB wall-clock averages and only indicative, but the ratio between QP and explicit laws is the point: about three orders of magnitude.");
}

// 16 ---------------------------------------------------------------- lab regulation
{
  const s = slide("CONTENT", "Laboratory results");
  title(s, "DC motor: regulation from x₀ = [2 A; 100 rad/s] to the origin");
  tsChart(s, { x: 0.6, y: 1.4, w: 6.0, h: 4.6, t: labT, yTitle: "Speed [rad/s]", title: "Rotor speed", window: [0, 0.5], xMajor: 0.1,
    series: [{ name: "Reference", values: L.ss_unc_zero.w, color: M.ref }, { name: "SS-MPC", values: L.ss_unc_zero.y, color: M.ss }, { name: "SS-MPC + QP", values: L.ss_con_zero.y, color: M.qp }] });
  tsChart(s, { x: 6.75, y: 1.4, w: 6.0, h: 4.6, t: labT, yTitle: "Voltage [V]", window: [0, 0.5], xMajor: 0.1, yMin: -20, yMax: 20,
    title: "Armature voltage (SS-MPC off-scale)", series: [{ name: "+15 V limit", values: lim(n(labT), 15), color: M.lim }, { name: "−15 V limit", values: lim(n(labT), -15), color: M.lim }, { name: "SS-MPC + QP", values: L.ss_con_zero.u, color: M.qp }] });
  card(s, 0.6, 6.15, 12.1, 0.7, "F3F7F8");
  T(s, `Unconstrained: settles in ${ts(L.ss_unc_zero)} s with |u| up to ${f(L.ss_unc_zero.umax_abs, 0)} V.  Constrained: ${ts(L.ss_con_zero)} s, |u| ≤ 15 V, overshoot ${f(segs(L.ss_con_zero)[0].os, 2)} %.  (GPC is not applicable: it assumes a known I/O history.)`, { x: 0.85, y: 6.2, w: 11.7, h: 0.6, fontSize: 14, valign: "middle" });
  s.addNotes("The 'reference zero' scenario from the laboratory menu: the motor starts at 100 rad/s with 2 A and must be brought to rest. This is a pure regulation problem that the state-space controller handles directly from the measured state. Again the unconstrained law brakes with more than 200 V; the QP saturates at −15 V for about a tenth of a second and settles slightly later. GPC is formulated on input–output history with zero initial conditions, so this scenario is specific to the state-space design.");
}

// 17 ---------------------------------------------------------------- lab GPC validation
{
  const s = slide("CONTENT", "Laboratory results");
  title(s, "DC motor: GPC validation case (hp = 3, λ = 0.8)");
  const t = L.io_json.t;
  tsChart(s, { x: 0.6, y: 1.4, w: 7.4, h: 2.75, t, yTitle: "Speed [rad/s]", window: [0, 2], xMajor: 0.25, legend: true,
    series: [{ name: "Reference", values: L.io_json.w, color: M.ref }, { name: "GPC output", values: L.io_json.y, color: M.gpc }] });
  tsChart(s, { x: 0.6, y: 4.2, w: 7.4, h: 2.65, t, yTitle: "Voltage [V]", window: [0, 2], xMajor: 0.25, legend: true,
    series: [{ name: "GPC control", values: L.io_json.u, color: M.gpc }] });
  stat(s, 8.4, 1.5, 2.1, f(segs(L.io_json)[0].os, 1) + " %", "overshoot", M.gpc, 30);
  stat(s, 10.6, 1.5, 2.1, ts(L.io_json) + " s", "settling (2 %)", M.gpc, 30);
  stat(s, 8.4, 3.0, 2.1, f(L.io_json.umax_abs, 2) + " V", "peak voltage", M.gpc, 30);
  stat(s, 10.6, 3.0, 2.1, "≈ 0", `steady-state error (${g(segs(L.io_json)[0].ess, 1)})`, M.gpc, 30);
  card(s, 8.4, 4.6, 4.3, 2.25, "F3F7F8");
  T(s, "Matches the course validation plot", { x: 8.6, y: 4.75, w: 3.9, h: 0.4, fontSize: 15, bold: true });
  T(s, "Reference 10 → 20 rad/s; voltage peak just under 4 V and the same overshoot shape as the reference figure of the laboratory theme.", { x: 8.6, y: 5.2, w: 3.9, h: 1.55, fontSize: 14, color: C.text2 });
  s.addNotes("This is the I/O controller with the settings from laboratory_io.json and the reference used in the course validation graphs. The response reproduces the expected shape: a peak voltage just below 4 V and about 7 % overshoot, with zero steady-state error. Since the plant is linear, the 100 → 200 rad/s case on the earlier slides is simply this response scaled by ten.");
}

// 18 ---------------------------------------------------------------- lab tuning
{
  const s = slide("CONTENT", "Laboratory results");
  title(s, "DC motor: the effort weights R and λ");
  const sR = arr(L.sweep_ss_R), sL = arr(L.sweep_io_lambda);
  barChart(s, { x: 0.6, y: 1.4, w: 6.0, h: 3.6, labels: sR.map((q) => "R = " + q.R), values: sR.map((q) => +q.umax.toFixed(0)), colors: [M.ss], title: "SS-MPC (N = 3): peak |u| [V]" });
  barChart(s, { x: 6.75, y: 1.4, w: 6.0, h: 3.6, labels: sL.map((q) => "λ = " + q.lambda), values: sL.map((q) => +q.umax.toFixed(0)), colors: [M.gpc], title: "GPC (hp = 3): peak |u| [V]" });
  table(s, [["R", ...sR.map((q) => String(q.R))], ["ρ (closed loop)", ...sR.map((q) => f(q.rho, 2))], ["IAE", ...sR.map((q) => f(q.IAE, 1))]], { pos: { x: 0.6, y: 5.15, w: 6.0, colW: [1.5, 0.9, 0.9, 0.9, 0.9, 0.9] }, fs: 12, hfs: 12 });
  table(s, [["λ", ...sL.map((q) => String(q.lambda))], ["ρ (closed loop)", ...sL.map((q) => f(q.rho, 2))], ["Overshoot %", ...sL.map((q) => f(q.os, 1))]], { pos: { x: 6.75, y: 5.15, w: 6.0, colW: [1.5, 0.9, 0.9, 0.9, 0.9, 0.9] }, fs: 12, hfs: 12 });
  T(s, "Larger R or λ → smaller voltage, slower poles. Even R = 20 or λ = 20 cannot meet ±15 V without constraints.", { x: 0.6, y: 6.55, w: 12.1, h: 0.35, fontSize: 13, italic: true, color: C.text2 });
  s.addNotes("Tuning sweeps on the 100 → 200 rad/s scenario. Increasing the control weight reduces the voltage peak monotonically for both controllers. For SS-MPC the closed-loop spectral radius is not monotonic: R = 0.2 gives the fastest poles, a nearly dead-beat design. For GPC, very large λ makes the loop sluggish and more oscillatory (overshoot rises to 36 %). In no case does weight tuning alone bring the voltage within ±15 V for a 100 rad/s step – the explicit constraint is required.");
}

// 19 ---------------------------------------------------------------- lab horizons
{
  const s = slide("CONTENT", "Laboratory results");
  title(s, "DC motor: effect of the horizon");
  const sN = arr(L.sweep_ss_N), sH = arr(L.sweep_io_hp);
  chip(s, 0.6, 1.5, M.ss, "SS-MPC: prediction horizon N", 3.6);
  table(s, [["N", "ρ", "Overshoot %", "Settling [s]", "Peak |u| [V]"], ...sN.map((q) => [String(q.N), f(q.rho, 3), f(q.os, 1), f(q.ts, 2), f(q.umax, 0)])],
    { pos: { x: 0.6, y: 2.05, w: 6.0, colW: [1.0, 1.1, 1.3, 1.3, 1.3] }, fs: 14, rowH: 0.4 });
  chip(s, 6.75, 1.5, M.gpc, "GPC: prediction horizon hp (hc = hp)", 4.2);
  table(s, [["hp", "ρ", "Overshoot %", "Settling [s]", "IAE"], ...sH.map((q) => [String(q.hp), f(q.rho, 3), f(q.os, 1), f(q.ts, 2), f(q.IAE, 1)])],
    { pos: { x: 6.75, y: 2.05, w: 6.0, colW: [1.0, 1.1, 1.3, 1.3, 1.3] }, fs: 14, rowH: 0.4 });
  card(s, 0.6, 5.0, 6.0, 1.75, "F3F7F8");
  T(s, "SS: converges after N ≈ 3", { x: 0.85, y: 5.12, w: 5.5, h: 0.4, fontSize: 15, bold: true });
  T(s, "With P = Q the finite-horizon gain approaches the infinite-horizon (LQR-like) solution quickly; longer N adds no performance, only QP size.", { x: 0.85, y: 5.52, w: 5.5, h: 1.25, fontSize: 14, color: C.text2 });
  card(s, 6.75, 5.0, 6.0, 1.75, "F3F7F8");
  T(s, "GPC: longer hp damps but delays", { x: 7.0, y: 5.12, w: 5.5, h: 0.4, fontSize: 15, bold: true });
  T(s, "Overshoot drops from 19 % to 5 %, yet settling grows: the set-point enters as w(t + hp) with no preview, so T(z⁻¹) spreads it over hp samples.", { x: 7.0, y: 5.52, w: 5.5, h: 1.25, fontSize: 13, color: C.text2 });
  s.addNotes("Horizon sweeps. For the state-space controller the gain is essentially unchanged from N = 3 upwards; the spectral radius converges to 0.209. For GPC the horizon has a stronger influence: hp = 2 is oscillatory, hp = 3 is the course choice, and longer horizons reduce overshoot but delay the response. The delay is an artefact of how the reference is fed: the implementation uses the current set-point as w(t + hp), so a step is only 'seen' gradually through the T polynomial. With reference preview, longer horizons would not penalise settling.");
}

// 20 ---------------------------------------------------------------- section project
section(4, "Project results – vehicle drivetrain", "Ts = 0.01 s · 30 s simulations · wheel-speed reference 20 → 50 rad/s at t = 15 s", "Project results",
  "Project results on the drivetrain.");

// 21 ---------------------------------------------------------------- repo tuning diagnosis
{
  const s = slide("CONTENT", "Project results");
  title(s, "Drivetrain: diagnosing the repository SS tuning");
  tsChart(s, { x: 0.6, y: 1.4, w: 7.6, h: 5.4, t: prjT, step: 5, yTitle: "Wheel speed [rad/s]", xMajor: 5,
    series: [
      { name: "Reference", values: P.ss_unc_ref0.w, color: M.ref },
      { name: "Repo SS-MPC", values: P.ss_unc_ref0.y, color: M.repo },
      { name: "Repo SS-MPC + QP (±80 N·m)", values: P.ss_con_ref0.y, color: M.qp80 },
      { name: "Re-tuned SS-MPC", values: P.sst_unc_ref.y, color: M.ss },
    ] });
  card(s, 8.45, 1.45, 4.25, 2.45, "F3F7F8");
  T(s, "Weights only on θ → K₁ ≈ 0", { x: 8.7, y: 1.6, w: 3.85, h: 0.4, fontSize: 16, bold: true, color: C.text1 });
  T(s, eqRuns(`Q = P = diag(0, 0, 10^{−3}) gives |K₁| ≈ ${sci(Math.max(...K1prjRepo.map(Math.abs)))}; ρ = ${f(P.ss_unc_ref.cl_rho, 5)} is the open-loop pole e^{−0.246·Ts}. The loop runs on the feed-forward u∞ only.`, { fontSize: 15, color: HX.dk2 }), { x: 8.7, y: 2.05, w: 3.85, h: 1.8 });
  card(s, 8.45, 4.15, 4.25, 2.65, "FBEDE8");
  T(s, "±80 N·m makes 50 rad/s infeasible", { x: 8.7, y: 4.35, w: 3.85, h: 0.4, fontSize: 16, bold: true, color: C.accent2 });
  T(s, `u∞(50) = ${f(uInfPrj[1], 1)} N·m > 80 N·m: the QP saturates and stays ${f(segs(P.ss_con_ref0)[1].ess, 1)} rad/s below the set-point. The theme range 0–120 N·m is feasible.`, { x: 8.7, y: 4.8, w: 3.85, h: 1.9, fontSize: 15, color: C.text2 });
  s.addNotes("Before comparing families on the drivetrain we diagnosed the state-space configuration stored in project_ss.json. Its weights penalise only the axle wrap with a tiny coefficient, so the optimal gain is around 10⁻⁶. The closed loop has the same slow pole as the open loop: the controller essentially applies the steady-state torque and waits for the 4-second vehicle dynamics – still not settled after 15 s. In addition, the ±80 N·m bound makes the 50 rad/s target infeasible. We therefore re-tuned: weight 100 on wheel speed and a 1-second horizon (N = 100), the same horizon as the GPC design.");
}

// 22 ---------------------------------------------------------------- retuned SS vs GPC
{
  const s = slide("CONTENT", "Project results");
  title(s, "Drivetrain: re-tuned SS-MPC vs GPC, both with a 1 s horizon");
  tsChart(s, { x: 0.6, y: 1.4, w: 6.0, h: 4.4, t: prjT, step: 5, yTitle: "Wheel speed [rad/s]", title: "Wheel speed", xMajor: 5,
    series: [{ name: "Reference", values: P.io_ref.w, color: M.ref }, { name: "SS-MPC (N = 100)", values: P.sst_unc_ref.y, color: M.ss }, { name: "GPC (hp = 100, λ = 1)", values: P.io_ref.y, color: M.gpc }] });
  tsChart(s, { x: 6.75, y: 1.4, w: 6.0, h: 4.4, t: prjT, step: 1, window: [14.5, 19.5], yTitle: "Torque [N·m]", title: "Engine torque around the second step", xMajor: 1,
    series: [{ name: "120 N·m (theme)", values: lim(n(prjT), 120), color: M.lim }, { name: "SS-MPC (N = 100)", values: P.sst_unc_ref.u, color: M.ss }, { name: "GPC (hp = 100, λ = 1)", values: P.io_ref.u, color: M.gpc }] });
  const rows = [["", "Settling [s]", "Overshoot %", "Peak |T_e| [N·m]", "max |ΔT_e| / step", "IAE"],
    [{ text: "SS-MPC", options: { bold: true, color: M.ss } }, ts(P.sst_unc_ref), f(segs(P.sst_unc_ref)[0].os, 2), f(P.sst_unc_ref.umax_abs, 0), f(P.sst_unc_ref.dumax_abs, 0), f(P.sst_unc_ref.IAE, 1)],
    [{ text: "GPC", options: { bold: true, color: M.gpc } }, ts(P.io_ref), f(segs(P.io_ref)[0].os, 2), f(P.io_ref.umax_abs, 0), f(P.io_ref.dumax_abs, 1), f(P.io_ref.IAE, 1)]];
  table(s, rows, { pos: { x: 0.6, y: 5.95, w: 12.1, colW: [2.1, 1.9, 1.9, 2.2, 2.2, 1.8] }, fs: 13, hfs: 13 });
  s.addNotes("With comparable horizons the two families behave similarly. SS-MPC settles in 1.8 s with no overshoot but starts each step with a very large torque spike, because its cost penalises the input level and not its increments. GPC penalises Δu, so its torque rises smoothly – ten times smaller per-sample changes – but it overshoots by 3 % and settles in 2.4 s. Both demand several hundred N·m, far beyond the 120 N·m engine limit: on this plant constraints are not optional.");
}

// 23 ---------------------------------------------------------------- constrained project
{
  const s = slide("CONTENT", "Project results");
  title(s, "Drivetrain: engine torque limited to 0 … 120 N·m (theme)");
  tsChart(s, { x: 0.6, y: 1.3, w: 6.0, h: 4.1, t: prjT, step: 5, yTitle: "Wheel speed [rad/s]", title: "Wheel speed", xMajor: 5,
    series: [{ name: "Reference", values: P.io_ref.w, color: M.ref }, { name: "SS-MPC + QP", values: P.sst_con_theme.y, color: M.qp }, { name: "GPC + saturation", values: P.io_ref_sat.y, color: M.sat }, { name: "SS-MPC + QP (±80)", values: P.sst_con_ref.y, color: M.qp80 }] });
  tsChart(s, { x: 6.75, y: 1.3, w: 6.0, h: 4.1, t: prjT, step: 5, yTitle: "Torque [N·m]", title: "Engine torque", xMajor: 5,
    series: [{ name: "120 N·m", values: lim(n(prjT), 120), color: M.lim }, { name: "SS-MPC + QP", values: P.sst_con_theme.u, color: M.qp }, { name: "GPC + saturation", values: P.io_ref_sat.u, color: M.sat }, { name: "SS-MPC + QP (±80)", values: P.sst_con_ref.u, color: M.qp80 }] });
  const rows = [["", "Settling 20 / 50 [s]", "Overshoot %", "Offset at 50 [rad/s]", "IAE", "Time / step"],
    [{ text: "SS-MPC + QP (0–120)", options: { bold: true, color: M.qp } }, `${ts(P.sst_con_theme, 0)} / ${ts(P.sst_con_theme, 1)}`, f(segs(P.sst_con_theme)[0].os, 2), f(segs(P.sst_con_theme)[1].ess, 3), f(P.sst_con_theme.IAE, 1), `${f(P.sst_con_theme.tc_mean_us / 1000, 2)} ms`],
    [{ text: "GPC + saturation", options: { bold: true, color: M.sat } }, `${ts(P.io_ref_sat, 0)} / ${ts(P.io_ref_sat, 1)}`, f(segs(P.io_ref_sat)[0].os, 2), f(segs(P.io_ref_sat)[1].ess, 3), f(P.io_ref_sat.IAE, 1), `${f(P.io_ref_sat.tc_mean_us, 1)} µs`],
    [{ text: "SS-MPC + QP (±80)", options: { bold: true, color: "6B7C86" } }, `${ts(P.sst_con_ref, 0)} / –`, f(segs(P.sst_con_ref)[0].os, 2), f(segs(P.sst_con_ref)[1].ess, 1), f(P.sst_con_ref.IAE, 1), `${f(P.sst_con_ref.tc_mean_us / 1000, 2)} ms`]];
  table(s, rows, { pos: { x: 0.6, y: 5.5, w: 12.1, colW: [2.6, 2.1, 1.6, 2.2, 1.6, 2.0] }, fs: 13, hfs: 13, rowH: 0.34 });
  s.addNotes("Now with the theme's torque range. The QP version of the re-tuned SS-MPC and GPC with simple clipping behave very similarly: both ride the 120 N·m limit and reach 50 rad/s after about 9 s, because the steady torque of 113.6 N·m leaves only 6 N·m of acceleration margin. The QP has no overshoot and a 13 % lower IAE. With the repository's ±80 N·m bound the second set-point simply cannot be reached. Note that clipping works acceptably here only because the limit is mostly active in a single direction; the QP offers a guarantee, clipping does not.");
}

// 24 ---------------------------------------------------------------- project tuning
{
  const s = slide("CONTENT", "Project results");
  title(s, "Drivetrain: horizon and λ trade-offs");
  const sN = arr(P.sweep_sst_N), sL = arr(P.sweep_io_lambda), sH = arr(P.sweep_io_hp);
  chip(s, 0.6, 1.5, M.ss, "SS-MPC re-tuned: N", 2.6);
  table(s, [["N", "Settling [s]", "Peak |T_e|"], ...sN.map((q) => [String(q.N), f(q.ts, 2), f(q.umax, 0)])], { pos: { x: 0.6, y: 2.0, w: 3.8, colW: [0.9, 1.45, 1.45] }, fs: 13 });
  chip(s, 4.75, 1.5, M.gpc, "GPC: λ (hp = 100)", 2.6);
  table(s, [["λ", "Settling [s]", "Overshoot %", "Peak |T_e|"], ...sL.map((q) => [String(q.lambda), f(q.ts, 2), f(q.os, 1), f(q.umax, 0)])], { pos: { x: 4.75, y: 2.0, w: 4.0, colW: [0.8, 1.1, 1.1, 1.0] }, fs: 13 });
  chip(s, 9.1, 1.5, M.gpc, "GPC: hp (λ = 1)", 2.4);
  table(s, [["hp", "Settling [s]", "Overshoot %"], ...sH.map((q) => [String(q.hp), q.ts === null ? "> 15" : f(q.ts, 2), f(q.os, 1)])], { pos: { x: 9.1, y: 2.0, w: 3.6, colW: [0.9, 1.35, 1.35] }, fs: 13 });
  card(s, 0.6, 4.75, 12.1, 2.0, "F3F7F8");
  bullets(s, [
    "The horizon must cover the slow dynamics: N = 10 (0.1 s) leaves SS-MPC at 8.5 s settling; from N ≈ 50 (0.5 s) it saturates at ≈ 1.8 s.",
    "GPC needs hp ≳ 50 to damp the 2.4 Hz shuffle mode: hp = 10–25 gives 33–48 % overshoot.",
    "λ moves GPC along a speed–torque curve: 881 N·m / 1.6 s at λ = 0.01 down to 207 N·m / 12 s at λ = 100.",
  ], { x: 0.85, y: 4.95, w: 11.6, h: 1.7, fontSize: 15 });
  s.addNotes("Tuning on the drivetrain. Unlike the DC motor, the horizon matters for both families because of the slow vehicle pole and the resonant mode. SS-MPC improves until about half a second of horizon. GPC with short horizons excites the shuffle mode badly; at hp = 100 overshoot is only 3 %. The control weight λ is the main knob trading speed against torque.");
}

// 25 ---------------------------------------------------------------- robustness
{
  const s = slide("CONTENT", "Comparison");
  title(s, "Robustness: offset under disturbance and model error");
  tsChart(s, { x: 0.6, y: 1.4, w: 6.0, h: 4.1, t: labT, window: [0.3, 0.98], autoY: true, yTitle: "Speed [rad/s]", title: "DC motor: −1 V input disturbance at 0.5 s", xMajor: 0.1,
    series: [{ name: "Reference", values: L.rob_dist_ss.w, color: M.ref }, { name: "SS-MPC", values: L.rob_dist_ss.y, color: M.ss }, { name: "GPC", values: L.rob_dist_io.y, color: M.gpc }] });
  tsChart(s, { x: 6.75, y: 1.4, w: 6.0, h: 4.1, t: prjT, window: [5, 14.9], autoY: true, step: 2, yTitle: "Wheel speed [rad/s]", title: "Drivetrain: −10 N·m torque loss at 7.5 s", xMajor: 2,
    series: [{ name: "Reference", values: P.rob_dist_sst.w, color: M.ref }, { name: "SS-MPC (re-tuned)", values: P.rob_dist_sst.y, color: M.ss }, { name: "GPC", values: P.rob_dist_io.y, color: M.gpc }] });
  const e = (r, i = 0) => f(Math.abs(segs(r)[i].ess), 3);
  table(s, [
    ["Steady-state error [rad/s]", "Lab: −1 V disturbance", "Lab: J +30 %, R +20 %", "Project: −10 N·m", "Project: m_v +25 %, k_f −20 %"],
    [{ text: "SS-MPC", options: { bold: true, color: M.ss } }, e(L.rob_dist_ss), `${e(L.rob_mis_ss)} / ${e(L.rob_mis_ss, 1)}`, e(P.rob_dist_sst), `${e(P.rob_mis_sst)} / ${e(P.rob_mis_sst, 1)}`],
    [{ text: "GPC", options: { bold: true, color: M.gpc } }, e(L.rob_dist_io), `${e(L.rob_mis_io)} / ${e(L.rob_mis_io, 1)}`, e(P.rob_dist_io), `${e(P.rob_mis_io)} / ${e(P.rob_mis_io, 1)}`],
  ], { pos: { x: 0.6, y: 5.7, w: 12.1, colW: [2.6, 2.2, 2.4, 2.2, 2.7] }, fs: 14, hfs: 13, rowH: 0.38 });
  s.addNotes(`Robustness tests that are not in the course requirements but reveal the most important structural difference. A constant input disturbance shifts the true equilibrium; the state-space controller still steers to the nominal target (x∞, u∞) and therefore keeps an offset – ${e(L.rob_dist_ss)} rad/s on the motor and ${e(P.rob_dist_sst)} rad/s on the drivetrain. GPC removes it completely thanks to the integrator. The same holds for parameter mismatch, where GPC pays with larger overshoot (16 % instead of 7 % on the motor). The standard remedy for SS-MPC is a disturbance observer or an incremental (Δu) formulation.`);
}

// 26 ---------------------------------------------------------------- rate & compute
{
  const s = slide("CONTENT", "Comparison");
  title(s, "Torque-rate limit and computational cost");
  barChart(s, { x: 0.6, y: 1.4, w: 6.0, h: 4.4, log: true, yMin: 1, title: "Drivetrain: max |ΔTe| per sample [N·m] (limit 2.5)",
    labels: ["SS-MPC", "SS-MPC + QP", "GPC", "GPC + sat."], values: [P.sst_unc_ref.dumax_abs, P.sst_con_theme.dumax_abs, P.io_ref.dumax_abs, P.io_ref_sat.dumax_abs].map((v) => +v.toFixed(1)),
    colors: [M.ss, M.qp, M.gpc, M.sat] });
  barChart(s, { x: 6.75, y: 1.4, w: 6.0, h: 4.4, log: true, yMin: 0.1, title: "Mean computation per sample [µs] (MATLAB)",
    labels: ["SS gain (lab)", "QP N=3 (lab)", "GPC (lab)", "SS gain (prj)", "QP N=100 (prj)", "GPC (prj)"],
    values: [L.ss_unc_ref.tc_mean_us, L.ss_con_ref.tc_mean_us, L.io_ref.tc_mean_us, P.sst_unc_ref.tc_mean_us, P.sst_con_theme.tc_mean_us, P.io_ref.tc_mean_us].map((v) => +v.toPrecision(3)),
    colors: [M.ss, M.qp, M.gpc, M.ss, M.qp, M.gpc] });
  card(s, 0.6, 5.95, 6.0, 0.9, "FBEDE8");
  T(s, "No design meets |ΔT_e| ≤ 2.5 N·m: it needs Δu rows in the QP (not yet encoded). GPC, penalising Δu, is closest.", { x: 0.8, y: 6.0, w: 5.6, h: 0.8, fontSize: 13, valign: "middle" });
  card(s, 6.75, 5.95, 6.0, 0.9, "F3F7F8");
  T(s, "QP time grows with N (100 variables on the drivetrain) but stays below Ts = 10 ms; linear laws are ~1000× cheaper.", { x: 6.95, y: 6.0, w: 5.6, h: 0.8, fontSize: 13, valign: "middle" });
  s.addNotes("Two remaining aspects. First, the project theme also limits the torque rate to 2.5 N·m per sample. None of the controllers satisfies it: the state-space designs penalise the input level, so they jump at set-point changes; GPC penalises increments and is closest, but still about twice above the bound. Encoding the rate limit requires extra Δu rows in the QP – our main open item. Second, computation: a QP with 100 decision variables costs under 2 ms in MATLAB, within the 10 ms sampling period, but three orders of magnitude more than the explicit laws.");
}

// 27 ---------------------------------------------------------------- overall table
{
  const s = slide("CONTENT", "Comparison");
  title(s, "Overall comparison");
  const yes = (b) => ({ text: b ? "yes" : "no", options: { bold: true, color: b ? M.ss : M.lim } });
  const rows = [["Plant · controller", "Settling [s]", "Overshoot %", "Peak |u|", "Input limit met", "Zero offset w/ disturbance", "Time / step"],
    ["Lab · SS-MPC", ts(L.ss_unc_ref), f(segs(L.ss_unc_ref)[0].os, 1), `${f(L.ss_unc_ref.umax_abs, 0)} V`, yes(false), yes(false), `${f(L.ss_unc_ref.tc_mean_us, 1)} µs`],
    ["Lab · SS-MPC + QP", ts(L.ss_con_ref), f(segs(L.ss_con_ref)[0].os, 1), "15 V", yes(true), yes(false), `${f(L.ss_con_ref.tc_mean_us / 1000, 2)} ms`],
    ["Lab · GPC", ts(L.io_ref), f(segs(L.io_ref)[0].os, 1), `${f(L.io_ref.umax_abs, 1)} V`, yes(false), yes(true), `${f(L.io_ref.tc_mean_us, 1)} µs`],
    ["Lab · GPC + saturation", ts(L.io_ref_sat), f(segs(L.io_ref_sat)[0].os, 1), "15 V", yes(true), yes(true), `${f(L.io_ref_sat.tc_mean_us, 1)} µs`],
    ["Project · SS-MPC (repo)", ts(P.ss_unc_ref0), f(segs(P.ss_unc_ref0)[0].os, 1), `${f(P.ss_unc_ref0.umax_abs, 0)} N·m`, yes(false), yes(false), `${f(P.ss_unc_ref0.tc_mean_us, 1)} µs`],
    ["Project · SS-MPC (re-tuned)", ts(P.sst_unc_ref), f(segs(P.sst_unc_ref)[0].os, 2), `${f(P.sst_unc_ref.umax_abs, 0)} N·m`, yes(false), yes(false), `${f(P.sst_unc_ref.tc_mean_us, 1)} µs`],
    ["Project · SS-MPC + QP (0–120)", ts(P.sst_con_theme), f(segs(P.sst_con_theme)[0].os, 2), "120 N·m", yes(true), yes(false), `${f(P.sst_con_theme.tc_mean_us / 1000, 2)} ms`],
    ["Project · GPC", ts(P.io_ref), f(segs(P.io_ref)[0].os, 1), `${f(P.io_ref.umax_abs, 0)} N·m`, yes(false), yes(true), `${f(P.io_ref.tc_mean_us, 1)} µs`],
    ["Project · GPC + saturation", ts(P.io_ref_sat), f(segs(P.io_ref_sat)[0].os, 1), "120 N·m", yes(true), yes(true), `${f(P.io_ref_sat.tc_mean_us, 1)} µs`],
  ];
  table(s, rows, { pos: { x: 0.6, y: 1.45, w: 12.1, colW: [3.2, 1.3, 1.35, 1.45, 1.55, 1.95, 1.3] }, fs: 14, hfs: 13, rowH: 0.48 });
  T(s, "Settling and overshoot on the first reference step (lab 0 → 100 rad/s, project 0 → 20 rad/s). Zero-offset column from the disturbance tests.", { x: 0.6, y: 6.55, w: 12.1, h: 0.35, fontSize: 11, italic: true, color: C.text2 });
  s.addNotes("One table for everything. Read it by columns: speed is comparable when horizons are comparable; only constrained variants respect the actuator; only GPC is offset-free; only the QP costs milliseconds. No single method wins every column, which is the main conclusion of the comparison.");
}

// 28 ---------------------------------------------------------------- when to use which
{
  const s = slide("CONTENT", "Conclusions");
  title(s, "State-space or input–output? Our verdict");
  card(s, 0.6, 1.45, 5.95, 4.05);
  chip(s, 0.85, 1.65, M.ss, "Choose state-space MPC when", 3.6);
  bullets(s, [
    "hard input/output/state limits must be guaranteed (QP)",
    "the states are measured or can be estimated",
    "a physical model with meaningful states exists (drivetrain torsion θ)",
    "regulation from arbitrary initial states is needed",
    "you can add integral action (disturbance model) for offset-free tracking",
  ], { x: 0.85, y: 2.2, w: 5.5, h: 3.2, fontSize: 15 });
  card(s, 6.75, 1.45, 5.95, 4.05);
  chip(s, 7.0, 1.65, M.gpc, "Choose input–output MPC (GPC) when", 4.1);
  bullets(s, [
    "only the output is measured; the model comes from identification",
    "offset-free tracking under disturbances and model errors is essential",
    "smooth actuation matters (Δu penalty, smallest |ΔT_e|)",
    "a fixed, cheap RST controller is desirable for embedded deployment",
    "constraints are mild or can be handled by clipping",
  ], { x: 7.0, y: 2.2, w: 5.5, h: 3.2, fontSize: 15 });
  card(s, 0.6, 5.75, 12.1, 1.05, C.text1, "bottom line");
  T(s, [
    { text: "Bottom line: ", options: { bold: true, color: HX.accent1 } },
    { text: "with equal horizons nominal performance is similar – the deciding factors are guaranteed constraints (state-space + QP) versus structural offset-free robustness (GPC).", options: { color: "FFFFFF" } },
  ], { x: 0.9, y: 5.85, w: 11.5, h: 0.85, fontSize: 16, valign: "middle" });
  s.addNotes("Our practical verdict. Both families are sound and give comparable nominal performance when tuned with comparable horizons. The choice depends on what the application requires: guaranteed constraint satisfaction and state information favour the state-space design; output-only measurements, robustness to offsets and simplicity favour GPC.");
}

// 29 ---------------------------------------------------------------- conclusions + future
{
  const s = slide("CONTENT", "Conclusions");
  title(s, "Conclusions and next steps");
  const cl = [
    "Both routes were implemented from first principles (prediction matrices, Diophantine recursion) and validated against the course figures.",
    "Constraints matter on both plants: unconstrained designs ask for 13× (lab) and 4–6× (project) the available input.",
    "SS-MPC tracks well only with the right weights and horizon – the repository drivetrain tuning was effectively open loop.",
    "GPC's integrator gives offset-free behaviour that our SS-MPC lacks; the QP is the only formulation with guaranteed limits.",
  ];
  cl.forEach((c, i) => {
    badge(s, 0.6, 1.75 + i * 1.3, 0.5, HX.accent1, String(i + 1), 15);
    T(s, c, { x: 1.3, y: 1.45 + i * 1.3, w: 6.2, h: 1.1, fontSize: 15, valign: "middle" });
  });
  card(s, 7.85, 1.45, 4.85, 5.35, "F3F7F8");
  T(s, "Next steps", { x: 8.1, y: 1.6, w: 4.4, h: 0.4, fontSize: 18, bold: true, color: C.accent2 });
  bullets(s, [
    "Offset-free SS-MPC: disturbance observer or Δu-augmented state",
    "Encode the remaining project limits: |ΔT_e| ≤ 2.5 N·m and engine/wheel speed bounds",
    "Constrained GPC: QP on ũ with the same G matrix",
    "Reference preview w(t + j) in GPC to remove the hp-dependent lag",
    "Kalman filter so SS-MPC needs only ω / ω_w",
    "Promote the re-tuned drivetrain weights into project_ss.json",
  ], { x: 8.1, y: 2.1, w: 4.45, h: 4.6, fontSize: 15 });
  s.addNotes("To conclude: both controller families are implemented and validated, and the comparison shows clear, explainable trade-offs. The most valuable next steps are to make the state-space controller offset-free, to encode the remaining project constraints – especially the torque rate – and to give GPC constraint handling and reference preview.");
}

// 30 ---------------------------------------------------------------- thanks
{
  const s = slide("DARK_TITLE", "Conclusions");
  s.addText("Thank you", { placeholder: "title" });
  s.addText("Questions and discussion", { placeholder: "body" });
  T(s, "Gavril Emil-Constantin  ·  Minea Eduard-Constantin", { x: 0.8, y: 4.55, w: 11.7, h: 0.5, fontSize: 20, bold: true, color: C.background1 });
  T(s, [
    { text: "Every figure is reproducible:", options: { breakLine: true } },
    { text: "matlab -batch \"run('_scratch/deck/mx_deck_experiments.m')\"", options: { fontFace: "Courier New", breakLine: true } },
    { text: "controllers in src/helpers · configurations in src/laboratory and src/project" },
  ], { x: 0.8, y: 5.15, w: 11.7, h: 1.3, fontSize: 14, color: C.accent5, lineSpacingMultiple: 1.2 });
  s.addNotes("Thank you. All numbers and charts in this presentation are regenerated by one MATLAB script from the repository code, so every figure can be reproduced.");
}

// ------------------------------------------------------------------ write + post-process
(async () => {
  await pres.writeFile({ fileName: OUT });
  // dashed reference / limit series in charts
  const JSZip = require(require.resolve("jszip", { paths: [require.resolve("pptxgenjs")] }));
  const zip = await JSZip.loadAsync(fs.readFileSync(OUT));
  const charts = Object.keys(zip.files).filter((k) => /^ppt\/charts\/chart\d+\.xml$/.test(k));
  for (const k of charts) {
    let x = await zip.file(k).async("string");
    x = x.replace(/<c:ser>[\s\S]*?<\/c:ser>/g, (ser) => {
      const nm = (ser.match(/<c:v>([^<]*)<\/c:v>/) || [])[1] || "";
      if (/Reference|Target|limit|N·m$|N·m \(theme\)|^120/.test(nm)) return ser.replace('<a:prstDash val="solid"/>', '<a:prstDash val="dash"/>');
      return ser;
    });
    zip.file(k, x);
  }
  fs.writeFileSync(OUT, await zip.generateAsync({ type: "nodebuffer", compression: "DEFLATE" }));
  if (APPLY) { const { applyTheme } = require(APPLY); await applyTheme(OUT, THEME); }
  console.log("wrote", OUT, "charts:", charts.length);
})();
