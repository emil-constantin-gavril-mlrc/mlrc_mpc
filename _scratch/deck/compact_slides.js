// ================================================================== COMPACT SLIDES
// Inserted by make_compact.sh between the shared header (theme, layouts, helpers)
// and the write step of build_deck.js. Plain language, few formulas.

const ok = (t = "✓") => ({ text: t, options: { bold: true, color: M.ss, fontSize: 20 } });
const no = (t = "✗") => ({ text: t, options: { bold: true, color: M.lim, fontSize: 20 } });
const mid = (t) => ({ text: t, options: { bold: true, color: "B7791F", fontSize: 15 } });

// 1 ---------------------------------------------------------------- title
{
  const s = slide("DARK_TITLE", "Introduction");
  s.addText("Predictive Control of a DC Motor and a Vehicle Drivetrain", { placeholder: "title" });
  s.addText("State-space MPC vs input–output MPC (GPC): which one, and when?", { placeholder: "body" });
  T(s, "Gavril Emil-Constantin  ·  Minea Eduard-Constantin", { x: 0.8, y: 4.55, w: 11.7, h: 0.5, fontSize: 20, bold: true, color: C.background1 });
  T(s, [
    { text: "Gheorghe Asachi Technical University of Iași · Faculty of Automatic Control and Computer Engineering", options: { breakLine: true } },
    { text: "Master programme Machine Learning, Robotics and Control · Year II · Modelling and Predictive Control", options: { breakLine: true } },
    { text: "Coordinator: Assoc. prof. dr. eng. Anca Maxim  ·  Iași, December 2026" },
  ], { x: 0.8, y: 5.15, w: 11.7, h: 1.1, fontSize: 14, color: C.accent5 });
  const xs = [9.2, 9.65, 10.1, 10.55, 11.0, 11.45, 11.9, 12.35];
  const ys = [1.15, 0.95, 0.82, 0.74, 0.70, 0.68, 0.67, 0.67];
  xs.forEach((x, i) => s.addShape(pres.shapes.OVAL, { x, y: ys[i], w: 0.16, h: 0.16, fill: { color: i < 3 ? HX.accent5 : HX.accent1 }, line: { color: i < 3 ? HX.accent5 : HX.accent1, width: 0 }, objectName: "horizon dot" }));
  s.addNotes("");
}

// 2 ---------------------------------------------------------------- what is MPC
{
  const s = slide("CONTENT", "Introduction");
  title(s, "Predictive control in one picture");
  const steps = [
    ["Predict", "A model forecasts how the machine will respond in the next moments."],
    ["Plan", "Pick the best sequence of commands: reach the target without overusing the actuator."],
    ["Act", "Apply only the first command of the plan."],
    ["Repeat", "Measure again and re-plan at the next sample (every 10–20 ms)."],
  ];
  steps.forEach(([h, d], i) => {
    const x = 0.6 + i * 3.08;
    card(s, x, 1.6, 2.85, 3.2);
    badge(s, x + 1.075, 1.85, 0.7, HX.accent1, String(i + 1), 22);
    T(s, h, { x: x + 0.2, y: 2.7, w: 2.45, h: 0.5, fontSize: 22, bold: true, align: "center", fontFace: "Cambria" });
    T(s, d, { x: x + 0.25, y: 3.3, w: 2.35, h: 1.4, fontSize: 15, color: C.text2, align: "center" });
    if (i < 3) s.addShape(pres.shapes.CHEVRON, { x: x + 2.9, y: 3.05, w: 0.14, h: 0.3, fill: { color: HX.accent5 }, line: { color: HX.accent5, width: 0 }, objectName: "arrow" });
  });
  card(s, 0.6, 5.15, 12.1, 1.55, C.text1, "analogy");
  T(s, [
    { text: "Like a driver: ", options: { bold: true, color: HX.accent1 } },
    { text: "you look a few hundred metres ahead, plan how to brake and steer, act a little – and keep re-planning as the road unfolds. The only question is which model the controller uses to look ahead.", options: { color: "FFFFFF" } },
  ], { x: 0.9, y: 5.25, w: 11.5, h: 1.35, fontSize: 17, valign: "middle" });
  s.addNotes("");
}

// 3 ---------------------------------------------------------------- two ways
{
  const s = slide("CONTENT", "Introduction");
  title(s, "Two ways to look ahead");
  const col = (x, color, chipTxt, head, lines) => {
    card(s, x, 1.5, 5.95, 4.15);
    chip(s, x + 0.25, 1.7, color, chipTxt, 3.6);
    T(s, head, { x: x + 0.3, y: 2.25, w: 5.4, h: 0.85, fontSize: 18, bold: true, fontFace: "Cambria" });
    bullets(s, lines, { x: x + 0.3, y: 3.15, w: 5.4, h: 2.4, fontSize: 16 });
  };
  col(0.6, M.ss, "SS (state-space) MPC", "Inside view: tracks the machine’s internal quantities (current, speeds, shaft twist).", [
    "Plans directly with physical limits → the QP version guarantees them through standard constraints",
    "Needs every internal quantity measured or estimated",
    "Hits the target exactly only if the model is exact",
  ]);
  col(6.75, M.gpc, "GPC (input–output) MPC", "Outside view: uses only the command history and the measured output.", [
    "Built-in integrator (D polynomial) → no steady-state error",
    "Smooth commands: it penalizes changes, not individual values",
    "Its unconstrained form does not impose limits for IO values the way the QP optimizer does for SS",
  ]);
  card(s, 0.6, 5.85, 12.1, 0.9, "F3F7F8");
  T(s, [
    { text: "GPC = Generalized Predictive Control", options: { bold: true } },
    { text: " (Clarke et al., 1987). We modeled controllers for both versions (SS & IO) of the two machines, plus a state-space version that solves an optimisation (QP) at every step to respect imposed constraints." },
  ], { x: 0.85, y: 5.92, w: 11.6, h: 0.76, fontSize: 14, valign: "middle", color: C.text2 });
  s.addNotes("");
}

// 4 ---------------------------------------------------------------- two machines
{
  const s = slide("CONTENT", "Introduction");
  title(s, "Two test machines");
  const mach = (x, color, chipTxt, name, rows, challenge) => {
    card(s, x, 1.5, 5.95, 5.25);
    chip(s, x + 0.25, 1.7, color, chipTxt, 2.3);
    T(s, name, { x: x + 0.3, y: 2.2, w: 5.4, h: 0.55, fontSize: 24, bold: true, fontFace: "Cambria" });
    rows.forEach(([k, v], i) => {
      T(s, k, { x: x + 0.3, y: 2.95 + i * 0.6, w: 1.9, h: 0.5, fontSize: 15, color: C.text2, valign: "middle" });
      T(s, v, { x: x + 2.2, y: 2.95 + i * 0.6, w: 3.5, h: 0.5, fontSize: 17, bold: true, valign: "middle" });
    });
    card(s, x + 0.25, 4.95, 5.45, 1.55, C.background1);
    T(s, "Challenge", { x: x + 0.45, y: 5.05, w: 5.0, h: 0.35, fontSize: 14, bold: true, color });
    T(s, challenge, { x: x + 0.45, y: 5.42, w: 5.05, h: 1.0, fontSize: 15, color: C.text2 });
  };
  mach(0.6, M.qp, "Laboratory", "DC motor", [["We command", "armature voltage"], ["We control", "rotor speed"], ["Hard limit", "±15 V"]],
    "Fast and easy to move – which tempts the controller to ask for far more voltage than the actuator could provide.");
  mach(6.75, M.gpc, "Project", "Vehicle drivetrain", [["We command", "engine torque"], ["We control", "wheel speed"], ["Hard limit", "0 – 120 N·m"]],
    "A shaft that oscillates (spring-damper @2.4 Hz) and a heavy, slow vehicle (≈ 4 s). Holding 50 rad/s already requires 114 N·m.");
  s.addNotes("");
}

// 5 ---------------------------------------------------------------- findings
{
  const s = slide("CONTENT", "Introduction");
  title(s, "What we found, in one slide");
  const items = [
    { v: "DC motor - 200 V vs 15 V", c: M.qp, h: "Limits must be built in", d: "Without them, the motor controller asks for 13× the available voltage. The QP version stays inside." },
    { v: "IO - 0 steady state error", c: M.gpc, h: "GPC shrugs off disturbances", d: "Integrator allows for efficient target tracking; state-space MPC does not compensate steady state error." },
    { v: "Drivetrain - 1.8 s vs 2.4 s", c: M.ss, h: "Same look-ahead, similar speed", d: "On the drivetrain both methods reach the target in about two seconds." },
    { v: "Constraint cost - µs vs ms", c: M.sat, vw: 5.9, h: "Guarantees cost computation", d: "Solving the QP takes ~1000× longer than the unconstrained control laws – still fast enough for our study case." },
  ];
  items.forEach((it, i) => {
    const x = 0.6 + (i % 2) * 6.15, y = 1.5 + Math.floor(i / 2) * 2.7;
    card(s, x, y, 5.95, 2.45);
    T(s, it.v, { x: x + 0.3, y: y + 0.25, w: it.vw || 5.4, h: 0.75, fontSize: 34, bold: true, color: it.c, fontFace: "Cambria", valign: "middle" });
    T(s, it.h, { x: x + 0.3, y: y + 1.05, w: 5.4, h: 0.38, fontSize: 18, bold: true });
    T(s, it.d, { x: x + 0.3, y: y + 1.5, w: 5.4, h: 0.85, fontSize: 15, color: C.text2 });
  });
  s.addNotes("");
}

// 6 ---------------------------------------------------------------- DC motor
{
  const s = slide("CONTENT", "Laboratory: DC motor");
  title(s, "DC motor: without limits, it asks for 200 V");
  tsChart(s, { x: 0.6, y: 1.35, w: 6.0, h: 4.35, t: labT, yTitle: "Speed [rad/s]", title: "Rotor speed", xMajor: 0.5, series: [
    { name: "Target", values: L.ss_unc_ref.w, color: M.ref },
    { name: "SS-MPC", values: L.ss_unc_ref.y, color: M.ss },
    { name: "SS-MPC + QP", values: L.ss_con_ref.y, color: M.qp },
    { name: "GPC", values: L.io_ref.y, color: M.gpc },
    { name: "GPC + clipping", values: L.io_ref_sat.y, color: M.sat }] });
  tsChart(s, { x: 6.75, y: 1.35, w: 6.0, h: 4.35, t: labT, yMin: -20, yMax: 45, yTitle: "Voltage [V]", title: "Voltage (SS-MPC off the chart: 200 V)", xMajor: 0.5, series: [
    { name: "+15 V limit", values: lim(n(labT), 15), color: M.lim },
    { name: "−15 V limit", values: lim(n(labT), -15), color: M.lim },
    { name: "SS-MPC + QP", values: L.ss_con_ref.u, color: M.qp },
    { name: "GPC", values: L.io_ref.u, color: M.gpc },
    { name: "GPC + clipping", values: L.io_ref_sat.u, color: M.sat }] });
  const tiles = [
    [M.ss, "SS-MPC", `${f(L.ss_unc_ref.umax_abs, 0)} V`, "fastest, but impossible"],
    [M.gpc, "GPC - FALSE", `${f(L.io_ref.umax_abs, 0)} V`, "gentler, still too much"],
    [M.qp, "SS-MPC + QP", "15 V", "on target in ~0.15 s"],
    [M.sat, "GPC + clipping - FALSE", "15 V", `on target in ${f(segs(L.io_ref_sat)[0].ts, 2)} s`],
  ];
  tiles.forEach(([c, nm, v, d], i) => {
    const x = 0.6 + i * 3.05;
    card(s, x, 5.85, 2.9, 0.95, "F3F7F8");
    T(s, nm, { x: x + 0.15, y: 5.9, w: 1.6, h: 0.4, fontSize: 13, bold: true, color: c, valign: "middle" });
    T(s, v, { x: x + 1.7, y: 5.9, w: 1.1, h: 0.4, fontSize: 18, bold: true, align: "right", valign: "middle", fontFace: "Cambria" });
    T(s, d, { x: x + 0.15, y: 6.32, w: 2.6, h: 0.4, fontSize: 12, color: C.text2, valign: "middle" });
  });
  s.addNotes("");
}

// 7 ---------------------------------------------------------------- drivetrain tuning
{
  const s = slide("CONTENT", "Project: drivetrain");
  title(s, "Drivetrain: the right tuning makes all the difference");
  tsChart(s, { x: 0.6, y: 1.35, w: 7.6, h: 5.4, t: prjT, step: 5, yTitle: "Wheel speed [rad/s]", xMajor: 5, series: [
    { name: "Target", values: P.ss_unc_ref0.w, color: M.ref },
    { name: "Original tuning", values: P.ss_unc_ref0.y, color: M.repo },
    { name: "Re-tuned", values: P.sst_unc_ref.y, color: M.ss }] });
  card(s, 8.45, 1.45, 4.25, 2.55, "F3F7F8");
  T(s, "Original tuning", { x: 8.7, y: 1.6, w: 3.8, h: 0.4, fontSize: 18, bold: true, color: M.repo });
  T(s, "It weighted only the shaft twist, so the controller barely reacted – the car still was not at speed after 15 s.", { x: 8.7, y: 2.05, w: 3.8, h: 1.8, fontSize: 15, color: C.text2 });
  card(s, 8.45, 4.2, 4.25, 2.55, "F3F7F8");
  T(s, "Re-tuned", { x: 8.7, y: 4.35, w: 3.8, h: 0.4, fontSize: 18, bold: true, color: M.ss });
  T(s, `Weight on the wheel speed and a 1-second look-ahead: on target in ${f(segs(P.sst_unc_ref)[0].ts, 1)} s.`, { x: 8.7, y: 4.8, w: 3.8, h: 1.8, fontSize: 15, color: C.text2 });
  s.addNotes("");
}

// 8 ---------------------------------------------------------------- SS vs GPC drivetrain
{
  const s = slide("CONTENT", "Project: drivetrain");
  title(s, [{ text: "Drivetrain unconstrained SS vs IO", options: { breakLine: true } }, { text: "Same look-ahead, similar speed" }]);
  tsChart(s, { x: 0.6, y: 1.35, w: 6.0, h: 4.3, t: prjT, step: 5, yTitle: "Wheel speed [rad/s]", title: "Wheel speed", xMajor: 5, series: [
    { name: "Target", values: P.io_ref.w, color: M.ref },
    { name: "SS-MPC", values: P.sst_unc_ref.y, color: M.ss },
    { name: "GPC", values: P.io_ref.y, color: M.gpc }] });
  tsChart(s, { x: 6.75, y: 1.35, w: 6.0, h: 4.3, t: prjT, window: [14.5, 19.5], yTitle: "Torque [N·m]", title: "Engine torque after the second step", xMajor: 1, series: [
    { name: "120 N·m limit", values: lim(n(prjT), 120), color: M.lim },
    { name: "SS-MPC", values: P.sst_unc_ref.u, color: M.ss },
    { name: "GPC", values: P.io_ref.u, color: M.gpc }] });
  const st = [
    ["Time to target", `${f(segs(P.sst_unc_ref)[0].ts, 1)} s`, `${f(segs(P.io_ref)[0].ts, 1)} s`],
    ["Overshoot", "0 %", `${f(segs(P.io_ref)[0].os, 0)} %`],
    ["Peak torque", `${f(P.sst_unc_ref.umax_abs, 0)} N·m`, `${f(P.io_ref.umax_abs, 0)} N·m`],
  ];
  st.forEach(([k, a, b], i) => {
    const x = 0.6 + i * 4.1;
    card(s, x, 5.8, 3.9, 1.0, "F3F7F8");
    T(s, k, { x: x + 0.2, y: 5.85, w: 3.5, h: 0.32, fontSize: 13, color: C.text2 });
    T(s, [{ text: a, options: { color: M.ss } }, { text: "  vs  ", options: { color: HX.accent5, fontSize: 14 } }, { text: b, options: { color: M.gpc } }],
      { x: x + 0.2, y: 6.17, w: 3.5, h: 0.55, fontSize: 22, bold: true, fontFace: "Cambria", valign: "middle" });
  });
  s.addNotes("");
}

// 9 ---------------------------------------------------------------- real engine limit
{
  const s = slide("CONTENT", "Project: drivetrain");
  title(s, "With the real engine limit, the engine is the bottleneck");
  tsChart(s, { x: 0.6, y: 1.35, w: 6.0, h: 4.6, t: prjT, step: 5, yTitle: "Wheel speed [rad/s]", title: "Wheel speed (torque 0–120 N·m)", xMajor: 5, series: [
    { name: "Target", values: P.io_ref.w, color: M.ref },
    { name: "SS-MPC + QP", values: P.sst_con_theme.y, color: M.qp },
    { name: "GPC + clipping", values: P.io_ref_sat.y, color: M.sat }] });
  tsChart(s, { x: 6.75, y: 1.35, w: 6.0, h: 4.6, t: prjT, step: 5, yTitle: "Torque [N·m]", title: "Engine torque", xMajor: 5, series: [
    { name: "120 N·m limit", values: lim(n(prjT), 120), color: M.lim },
    { name: "SS-MPC + QP", values: P.sst_con_theme.u, color: M.qp },
    { name: "GPC + clipping", values: P.io_ref_sat.u, color: M.sat }] });
  card(s, 0.6, 6.1, 12.1, 0.7, "F3F7F8");
  T(s, [
    { text: "Both reach 50 rad/s in ≈ 9 s ", options: { bold: true } },
    { text: "– holding it already takes 114 of the 120 N·m. The QP adds no overshoot and a guarantee; clipping just cuts the command." },
  ], { x: 0.85, y: 6.15, w: 11.7, h: 0.6, fontSize: 15, valign: "middle" });
  s.addNotes("");
}

// 10 ---------------------------------------------------------------- disturbances
{
  const s = slide("CONTENT", "Comparison");
  title(s, "Disturbances: only GPC returns exactly to target");
  tsChart(s, { x: 0.6, y: 1.35, w: 6.0, h: 4.4, t: labT, window: [0.3, 0.98], autoY: true, yTitle: "Speed [rad/s]", title: "DC motor loses 1 V at t = 0.5 s", xMajor: 0.1, series: [
    { name: "Target", values: L.rob_dist_ss.w, color: M.ref },
    { name: "SS-MPC", values: L.rob_dist_ss.y, color: M.ss },
    { name: "GPC", values: L.rob_dist_io.y, color: M.gpc }] });
  tsChart(s, { x: 6.75, y: 1.35, w: 6.0, h: 4.4, t: prjT, window: [5, 14.9], step: 2, autoY: true, yTitle: "Wheel speed [rad/s]", title: "Engine loses 10 N·m at t = 7.5 s", xMajor: 2, series: [
    { name: "Target", values: P.rob_dist_sst.w, color: M.ref },
    { name: "SS-MPC", values: P.rob_dist_sst.y, color: M.ss },
    { name: "GPC", values: P.rob_dist_io.y, color: M.gpc }] });
  card(s, 0.6, 5.9, 12.1, 0.9, "F3F7F8");
  T(s, [
    { text: "Lasting error – SS-MPC: ", options: { bold: true } },
    { text: `${f(segs(L.rob_dist_ss)[0].ess, 2)} rad/s (motor), ${f(segs(P.rob_dist_sst)[0].ess, 2)} rad/s (drivetrain).  `, options: { color: M.ss, bold: true } },
    { text: "GPC: ", options: { bold: true } },
    { text: "0. ", options: { color: M.gpc, bold: true } },
    { text: "GPC’s built-in integral action keeps correcting until the error is gone. Same result with a wrong model." },
  ], { x: 0.85, y: 5.95, w: 11.7, h: 0.8, fontSize: 15, valign: "middle" });
  s.addNotes("");
}

// 11 ---------------------------------------------------------------- smoothness & cost
{
  const s = slide("CONTENT", "Comparison");
  title(s, "Smoothness and computing cost");
  barChart(s, { x: 0.6, y: 1.35, w: 6.0, h: 4.5, log: true, yMin: 1, title: "Biggest torque jump per step [N·m] (drivetrain, log scale)",
    labels: ["SS-MPC", "SS-MPC + QP", "GPC", "GPC + clipping"], values: [P.sst_unc_ref.dumax_abs, P.sst_con_theme.dumax_abs, P.io_ref.dumax_abs, P.io_ref_sat.dumax_abs].map((v) => +v.toFixed(1)),
    colors: [M.ss, M.qp, M.gpc, M.sat] });
  barChart(s, { x: 6.75, y: 1.35, w: 6.0, h: 4.5, log: true, yMin: 0.1, title: "Computing time per step [µs] (log scale)",
    labels: ["SS-MPC", "SS-MPC + QP", "GPC"], values: [P.sst_unc_ref.tc_mean_us, P.sst_con_theme.tc_mean_us, P.io_ref.tc_mean_us].map((v) => +v.toPrecision(2)),
    colors: [M.ss, M.qp, M.gpc] });
  card(s, 0.6, 6.0, 6.0, 0.8, "F3F7F8");
  T(s, "GPC is the smoothest: it penalises changes in torque. (Theme asks ≤ 2.5 N·m – not yet met by any.)", { x: 0.8, y: 6.05, w: 5.6, h: 0.7, fontSize: 13, valign: "middle" });
  card(s, 6.75, 6.0, 6.0, 0.8, "F3F7F8");
  T(s, "The QP takes ~2 ms instead of ~1 µs – still well within the 10 ms step.", { x: 6.95, y: 6.05, w: 5.6, h: 0.7, fontSize: 13, valign: "middle" });
  s.addNotes("");
}

// 12 ---------------------------------------------------------------- scorecard
{
  const s = slide("CONTENT", "Comparison");
  title(s, "Scorecard");
  const rows = [
    ["", "SS-MPC", "SS-MPC + QP", "GPC"],
    ["Fast response", ok(), ok(), ok()],
    ["Guaranteed to respect the actuator limit", no(), ok(), mid("only by clipping")],
    ["Zero lasting error under disturbances", no(), no(), ok()],
    ["Smooth commands", no(), mid("partly"), ok()],
    ["Light computation", ok(), mid("~1–2 ms"), ok()],
    ["Needs only the measured output", no(), no(), ok()],
  ];
  table(s, rows, { pos: { x: 0.6, y: 1.45, w: 12.1, colW: [5.2, 2.3, 2.3, 2.3] }, fs: 16, hfs: 16, rowH: 0.56 });
  card(s, 0.6, 5.65, 12.1, 1.1, C.text1, "bottom line");
  T(s, [
    { text: "Bottom line: ", options: { bold: true, color: HX.accent1 } },
    { text: "performance is similar – choose state-space MPC + QP when limits must be guaranteed, GPC when robustness and simplicity matter most.", options: { color: "FFFFFF" } },
  ], { x: 0.9, y: 5.75, w: 11.5, h: 0.9, fontSize: 17, valign: "middle" });
  s.addNotes("");
}

// 13 ---------------------------------------------------------------- conclusions
{
  const s = slide("CONTENT", "Conclusions");
  title(s, "Conclusions and next steps");
  const cl = [
    "Both methods were built from scratch and checked against the course results.",
    "Limits matter: unconstrained controllers ask for several times the available voltage or torque.",
    "Tuning matters: the same method went from “barely reacting” to on target in 1.8 s.",
    "No universal winner: guaranteed limits (state-space + QP) vs built-in robustness (GPC).",
  ];
  cl.forEach((c, i) => {
    badge(s, 0.6, 1.65 + i * 1.25, 0.55, HX.accent1, String(i + 1), 16);
    T(s, c, { x: 1.4, y: 1.55 + i * 1.25, w: 6.1, h: 0.8, fontSize: 17, valign: "middle" });
  });
  card(s, 7.85, 1.45, 4.85, 5.3, "F3F7F8");
  T(s, "Next steps", { x: 8.1, y: 1.65, w: 4.4, h: 0.45, fontSize: 20, bold: true, color: C.accent2 });
  bullets(s, [
    "Give state-space MPC integral action (zero lasting error)",
    "Add the torque-change limit (≤ 2.5 N·m per step)",
    "Teach GPC the limits (constrained GPC)",
    "Estimate the internal states from the speed only",
  ], { x: 8.1, y: 2.25, w: 4.4, h: 4.3, fontSize: 16 });
  s.addNotes("");
}

// 14 ---------------------------------------------------------------- thanks
{
  const s = slide("DARK_TITLE", "Conclusions");
  s.addText("Thank you", { placeholder: "title" });
  s.addText("Questions and discussion", { placeholder: "body" });
  T(s, "Gavril Emil-Constantin  ·  Minea Eduard-Constantin", { x: 0.8, y: 4.55, w: 11.7, h: 0.5, fontSize: 20, bold: true, color: C.background1 });
  T(s, "Technical details (equations, tuning sweeps, full tables) are in our backup slides.", { x: 0.8, y: 5.15, w: 11.7, h: 0.8, fontSize: 14, color: C.accent5 });
  s.addNotes("");
}
