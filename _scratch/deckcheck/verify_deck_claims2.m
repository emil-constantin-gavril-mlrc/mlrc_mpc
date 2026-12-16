function verify_deck_claims2()
% Batch 2 of the deck audit (batch 1 = verify_deck_claims.m).
% Covers: project re-tuned configuration, "GPC + saturation" curves (which the
% shipped src/ cannot produce: simulateAndPlotMPC_IO never reads u_min/u_max),
% horizon / weight sweeps, closed-loop pole radii, robustness offsets, QP timing.
% Metrics follow the deck harness conventions (_scratch/deck/mx_deck_experiments.m
% pack/stepMetrics): IAE = sum(|w-y|)*Ts, per-reference-segment 2 % settling band,
% overshoot referenced to the value at the beginning of the segment.
clear; clc;

root = fileparts(fileparts(fileparts(mfilename('fullpath'))));   % .../mlrc_mpc
src  = fullfile(root, 'src');
TMP  = fileparts(mfilename('fullpath'));
addpath(genpath(src));

labSS = fullfile(src, 'laboratory', 'laboratory_ss.json');
labIO = fullfile(src, 'laboratory', 'laboratory_io.json');
prjSS = fullfile(src, 'project', 'project_ss.json');
prjIO = fullfile(src, 'project', 'project_io.json');

%% ======================= LABORATORY =======================
fprintf('\n########## LAB  Ts=0.02 s, N=3, 2 s, refs 100 -> 200 at t = 1 s ##########\n');
TsL = 0.02; simL = 2; NL = 3; refLab = [0 100; 1 200];
cfgLS = jsondecode(fileread(labSS));

rl = runMPCStudy(TsL, simL, [0;0], labSS, 'unconstrained', 'coded', NL);
segReport('S15 row1  SS-MPC (unconstrained)', rl.unconstrained.t, rl.unconstrained.yHist(1,:), ...
          rl.unconstrained.uHist, refLab, TsL, 15);
K1 = rl.KMPC(1,:);
fprintf('          K1 = [%.4f %.4f]  rho = %.5f\n', K1(1), K1(2), ...
        max(abs(eig(rl.Ad + rl.Bd*K1))));

rcL = runMPCStudy(TsL, simL, [0;0], labSS, 'constrained', 'coded', NL);
t0 = tic;
[xHL, uHL, yHL, tQL] = qpRun(rcL, cfgLS, NL, [0;0], simL, TsL);
fprintf('S15 row2  SS-MPC + QP   total QP loop = %.1f ms  -> %.3f ms/sample\n', ...
        toc(t0)*1e3, toc(t0)/numel(tQL)*1e3);
segReport('S15 row2  SS-MPC + QP', tQL, yHL(1,:), uHL, refLab, TsL, 15);

% GPC on the same reference as the SS rows (shipped laboratory_io.json steps
% 10 -> 20, so the deck's 100 -> 200 GPC curves require another config file).
cfgLI = jsondecode(fileread(labIO));
cfgLI.constraints.referencesCoded = num2cellRows(refLab);
tmpLabIO = fullfile(TMP, 'tmp_lab_io_200.json');
writeJson(tmpLabIO, cfgLI);
ioL2 = runMPCStudyIO(TsL, simL, tmpLabIO, 'coded');
segReport('S15 row3  GPC (hp = 3, lambda = 0.8)', ioL2.t, ioL2.yHist, ioL2.uHist, refLab, TsL, 15);

[Ai, Bi, di, Ci, Di] = ioPolys(labIO, TsL);
[Ri, Si, Ti, gami] = rstPolys(Ai, Bi, Ci, Di, di, cfgLI.ioMPC.hp, cfgLI.ioMPC.lambda);
wLab = wOf(refLab, TsL, simL);
[yG, uG] = ioClosed(Ai, Bi, Di, di, Ri, Si, Ti, wLab, []);
fprintf('          ioClosed (local replica) vs shipped runMPCStudyIO: max diff = %.2e\n', ...
        max(abs(yG(1:numel(ioL2.yHist)) - ioL2.yHist(1:numel(yG)))));
[yGS, uGS] = ioClosed(Ai, Bi, Di, di, Ri, Si, Ti, wLab, [cfgLI.constraints.u_min, cfgLI.constraints.u_max]);
segReport('S15 row4  GPC + saturation +-15 V (PROPOSED PATCH)', tOf(simL,TsL), yGS, uGS(1:end-1), refLab, TsL, 15);
fprintf('          GPC closed-loop rho (A*R*D + z^-d*B*S) = %.4f   (deck 0.63)\n', ioRho(Ai,Bi,Di,di,Ri,Si));

% sweeps: SS horizon / weight, GPC lambda / horizon  (LONG S18, S19)
fprintf('--- S19 left: SS horizon sweep (rho / os%% / ts / peak|u|) ---\n');
for N = [1 2 3 5 10 20]
    [~, ~, ~, ~, K] = buildMF(rl.Ad, rl.Bd, N, cfgLS.penalMatrices.P, cfgLS.penalMatrices.Q, cfgLS.penalMatrices.R);
    rN = runMPCStudy(TsL, simL, [0;0], labSS, 'unconstrained', 'coded', N);
    m = segs(tOf(simL,TsL), rN.unconstrained.yHist(1,:), refLab, TsL);
    fprintf('   N=%3d  rho=%.3f  os=%.1f  ts=%.2f  peak|u|=%.1f  (deck rho 0.290 0.222 0.209 0.209 0.209 0.209)\n', ...
        N, max(abs(eig(rl.Ad + rl.Bd*K(1,:)))), m(2).os, m(2).ts, max(abs(rN.unconstrained.uHist)));
end
fprintf('--- S18 left: SS R sweep, Q = P = diag(0,10) fixed ---\n');
for Rv = [0.002 0.02 0.2 2 20]
    cfgR = cfgLS; cfgR.constraints.u_min = -1e6; cfgR.constraints.u_max = 1e6;
    cfgR.penalMatrices.R = Rv;
    fR = fullfile(TMP, 'tmp_lab_R.json'); writeJson(fR, cfgR);
    [~, ~, ~, ~, K] = buildMF(rl.Ad, rl.Bd, NL, cfgLS.penalMatrices.P, cfgLS.penalMatrices.Q, Rv);
    rR = runMPCStudy(TsL, simL, [0;0], fR, 'unconstrained', 'coded', NL);
    m = segs(tOf(simL,TsL), rR.unconstrained.yHist(1,:), refLab, TsL);
    fprintf('   R=%-6.3g rho=%.3f  os=%.1f  ts=%.2f  peak|u|=%.1f  IAE=%.1f\n', Rv, ...
        max(abs(eig(rl.Ad + rl.Bd*K(1,:)))), m(2).os, m(2).ts, max(abs(rR.unconstrained.uHist)), ...
        sum(abs(wLab - rR.unconstrained.yHist(1,:)))*TsL);
end
fprintf('--- S18 right: GPC lambda sweep, hp = 3 (rho / os%% / peak|u|) ---\n');
for lam = [0.01 0.1 0.8 5 20]
    [Rl, Sl, Tl, ~] = rstPolys(Ai, Bi, Ci, Di, di, 3, lam);
    [yl, ul] = ioClosed(Ai, Bi, Di, di, Rl, Sl, Tl, wLab, []);
    m = segs(tOf(simL,TsL), yl, refLab, TsL);
    fprintf('   lam=%-5.2f rho=%.3f  os=%.1f  ts=%.2f  peak|u|=%.1f  (deck 0.37 0.53 0.63 0.78 0.90)\n', ...
        lam, ioRho(Ai,Bi,Di,di,Rl,Sl), m(2).os, m(2).ts, max(abs(ul)));
end
fprintf('--- S19 right: GPC hp sweep, lambda = 0.8 (rho / ts / IAE) ---\n');
for hp = [2 3 5 10 20]
    [Rh, Sh, Th, ~] = rstPolys(Ai, Bi, Ci, Di, di, hp, 0.8);
    [yh, uh] = ioClosed(Ai, Bi, Di, di, Rh, Sh, Th, wLab, []);
    m = segs(tOf(simL,TsL), yh, refLab, TsL);
    fprintf('   hp=%3d  rho=%.3f  ts=%.2f  IAE=%.1f  (deck 0.750 0.626 0.615 0.604 0.604)\n', ...
        hp, ioRho(Ai,Bi,Di,di,Rh,Sh), m(2).ts, sum(abs(wLab - yh))*TsL);
end

% robustness (LONG S25 lab cells): -1 V input disturbance at 0.5 s
fprintf('--- S25 lab: SS offset with -1 V at 0.5 s, nominal / J*1.3 / R*1.2 (deck 0.508 / 0.153 / 0.305)\n');
off = distSS(rl, rl.Ad, rl.Bd, rl.Cd, [0;0], 0.5, -1, TsL, simL, refLab);
fprintf('   nominal SS    offset = %.4f\n', off);
pf = perturbPlant(labSS, rl.Ad*0 + eye(2)*0, struct('J',1.3), TsL);   % J +30 %
off = distSS(rl, pf.Ad, pf.Bd, pf.Cd, [0;0], 0.5, -1, TsL, simL, refLab);
fprintf('   plant J*1.3   offset = %.4f\n', off);
pf = perturbPlant(labSS, eye(2), struct('R',1.2), TsL);               % R +20 %
off = distSS(rl, pf.Ad, pf.Bd, pf.Cd, [0;0], 0.5, -1, TsL, simL, refLab);
fprintf('   plant R*1.2   offset = %.4f\n', off);
cfgLJ = cfgLI; cfgLJ.physical.J = cfgLJ.physical.J*1.3;
fLJ = fullfile(TMP,'tmp_lab_io_J.json'); writeJson(fLJ, cfgLJ);
[AJ, BJ, dJ, ~, ~] = ioPolys(fLJ, TsL);
[yJ, ~] = ioClosed(AJ, BJ, Di, dJ, Ri, Si, Ti, wLab, []);
fprintf('   GPC J*1.3     offset = %.4f  (deck 0.000)\n', 200 - yJ(end));
cfgLR = cfgLI; cfgLR.physical.R = cfgLR.physical.R*1.2;
fLR = fullfile(TMP,'tmp_lab_io_R.json'); writeJson(fLR, cfgLR);
[AR, BR, dR, ~, ~] = ioPolys(fLR, TsL);
[yR, ~] = ioClosed(AR, BR, Di, dR, Ri, Si, Ti, wLab, []);
fprintf('   GPC R*1.2     offset = %.4f  (deck 0.000)\n', 200 - yR(end));

%% ======================= PROJECT =======================
fprintf('\n########## PROJECT  Ts=0.01 s, 30 s, refs 20 -> 50 at t = 15 s ##########\n');
TsP = 0.01; simP = 30; refPrj = [0 20; 15 50];
cfgP = jsondecode(fileread(prjSS));

% (a) re-tuned weights (deck "re-tuned": Q = P = diag(0,100,0), R = 0.2, N = 100)
cfgT = cfgP;
cfgT.penalMatrices.Q = diag([0 100 0]);
cfgT.penalMatrices.P = diag([0 100 0]);
fT = fullfile(TMP, 'tmp_prj_tuned.json'); writeJson(fT, cfgT);
rt = runMPCStudy(TsP, simP, [0;0;0], fT, 'unconstrained', 'coded', 100);
K1t = rt.KMPC(1,:);
fprintf('S09  re-tuned K1 = [%.2f %.2f %.2f]  rho = %.4f   (deck -0.58 -11.52 -20.59 / 0.9844)\n', ...
        K1t(1), K1t(2), K1t(3), max(abs(eig(rt.Ad + rt.Bd*K1t))));
segReport('S22  SS-MPC re-tuned N=100 (shipped +-80 bounds only reported, no QP)', ...
          rt.unconstrained.t, rt.unconstrained.yHist(1,:), rt.unconstrained.uHist, refPrj, TsP, 80);

% (b) QP with the shipped +-80 N*m bounds (LONG S21 / S23 last row)
rcT = runMPCStudy(TsP, simP, [0;0;0], fT, 'constrained', 'coded', 100);
t0 = tic;
[xH2, uH2, yH2, tQ2] = qpRun(rcT, cfgT, 100, [0;0;0], simP, TsP);
fprintf('S23  QP +-80        total QP loop = %.0f ms -> %.2f ms/sample\n', toc(t0)*1e3, toc(t0)/numel(tQ2)*1e3);
segReport('S23  SS-MPC + QP (+-80 N*m)', tQ2, yH2(1,:), uH2, refPrj, TsP, 80);
fprintf('          y(30 s) = %.4f   (deck 34.8144, offset 15.2)\n', yH2(1,end));

% (c) QP with the theme bounds 0..120 N*m, wheel speed 0..247.1 rad/s
cfgTh = cfgT;
cfgTh.constraints.u_min = 0;
cfgTh.constraints.u_max = cfgTh.physical.Te_max;
cfgTh.constraints.y_min = cfgTh.physical.ww_min;
cfgTh.constraints.y_max = cfgTh.physical.ww_max;
fTh = fullfile(TMP, 'tmp_prj_theme.json'); writeJson(fTh, cfgTh);
rcTh = runMPCStudy(TsP, simP, [0;0;0], fTh, 'constrained', 'coded', 100);
t0 = tic;
[xH3, uH3, yH3, tQ3] = qpRun(rcTh, cfgTh, 100, [0;0;0], simP, TsP);
fprintf('S23  QP 0-120       total QP loop = %.0f ms -> %.2f ms/sample\n', toc(t0)*1e3, toc(t0)/numel(tQ3)*1e3);
segReport('S23  SS-MPC + QP (0-120 N*m theme bounds)', tQ3, yH3(1,:), uH3, refPrj, TsP, 120);
fprintf('          min u = %.4f  max u = %.4f  (deck min 45.4595, final 113.649)\n', min(uH3), max(uH3));

% (d) GPC exactly as shipped (hp = 100, lambda = 1, refs 20 -> 50)
[AiP, BiP, dP, CiP, DiP] = ioPolys(prjIO, TsP);
fprintf('S11  project I/O: d = %d  hi = %d  hp = 100  hc = %d   (deck states d = 0, hp = hc = 100)\n', ...
        dP, dP+1, 100-dP);
ioP = runMPCStudyIO(TsP, simP, prjIO, 'coded');
fprintf('S11  S(1) = %.4f  T(1) = %.4f   (deck 0.9574 / 0.9574)\n', sum(ioP.S), sum(ioP.T));
segReport('S22  GPC (hp = 100, lambda = 1)', ioP.t, ioP.yHist, ioP.uHist, refPrj, TsP, 120);

% (e) GPC + saturation 0..120 N*m (patch: apply u_min/u_max inside the RST loop)
wPrj = wOf(refPrj, TsP, simP);
[Rp, Sp, Tp, gamp] = rstPolys(AiP, BiP, CiP, DiP, dP, 100, 1);
[yP, uP] = ioClosed(AiP, BiP, DiP, dP, Rp, Sp, Tp, wPrj, []);
fprintf('          ioClosed replica vs shipped: max diff = %.2e\n', ...
        max(abs(yP(1:numel(ioP.yHist)) - ioP.yHist(1:numel(yP)))));
[yPS, uPS] = ioClosed(AiP, BiP, DiP, dP, Rp, Sp, Tp, wPrj, [0, cfgP.physical.Te_max]);
segReport('S23  GPC + saturation 0-120 N*m (PROPOSED PATCH)', tOf(simP,TsP), yPS, uPS(1:end-1), refPrj, TsP, 120);

% (f) robustness (LONG S25 project cells, SHORT S10): -10 N*m at 7.5 s, ref 20
refHold = [0 20];
off = distSS(rt, rt.Ad, rt.Bd, rt.Cd, [0;0;0], 7.5, -10, TsP, 15, refHold);
fprintf('S25  SS re-tuned nominal        offset = %.4f  (deck 0.459; SHORT S10 final 19.5409)\n', off);
pfP = perturbPlant(prjSS, eye(3), struct('mv',1.25), TsP);
off = distSS(rt, pfP.Ad, pfP.Bd, pfP.Cd, [0;0;0], 7.5, -10, TsP, 15, refHold);
fprintf('S25  SS re-tuned mv*1.25        offset = %.4f  (deck 0.002)\n', off);
pfP = perturbPlant(prjSS, eye(3), struct('kf',0.8), TsP);
off = distSS(rt, pfP.Ad, pfP.Bd, pfP.Cd, [0;0;0], 7.5, -10, TsP, 15, refHold);
fprintf('S25  SS re-tuned kf*0.80        offset = %.4f  (deck 0.005)\n', off);
cfgPJ = jsondecode(fileread(prjIO)); cfgPJ.physical.mv = cfgPJ.physical.mv*1.25;
fPJ = fullfile(TMP,'tmp_prj_io_mv.json'); writeJson(fPJ, cfgPJ);
[AM, BM, dM, ~, ~] = ioPolys(fPJ, TsP);
[yM, ~] = ioClosed(AM, BM, DiP, dM, Rp, Sp, Tp, wOf(refHold,TsP,15), []);
fprintf('S25  GPC mv*1.25               offset = %.4f  (deck 0.000)\n', 20 - yM(end));
cfgPK = jsondecode(fileread(prjIO)); cfgPK.physical.kf = cfgPK.physical.kf*0.8;
fPK = fullfile(TMP,'tmp_prj_io_kf.json'); writeJson(fPK, cfgPK);
[AK, BK, dK, ~, ~] = ioPolys(fPK, TsP);
[yK, ~] = ioClosed(AK, BK, DiP, dK, Rp, Sp, Tp, wOf(refHold,TsP,15), []);
fprintf('S25  GPC kf*0.80               offset = %.4f  (deck 0.000)\n', 20 - yK(end));

fprintf('\nDone.\n');
end

% =====================================================================
function s = num2cellRows(M)
    s = mat2cell(M, ones(1, size(M,1)), size(M,2));
end

function writeJson(fn, s)
    % jsonencode collapses a 1-by-2 numeric row to a flat array, which then
    % decodes as a 2-by-1 column and breaks resolveJsonSSModel -> keep rows.
    f = s.constraints;
    if isnumeric(f.referencesZero),  s.constraints.referencesZero  = num2cellRows(f.referencesZero);  end
    if isnumeric(f.referencesCoded), s.constraints.referencesCoded = num2cellRows(f.referencesCoded); end
    fid = fopen(fn, 'w'); fwrite(fid, jsonencode(s, 'PrettyPrint', true)); fclose(fid);
end

function [phi, gam, G, F, K] = buildMF(Ad, Bd, N, P, Q, R)
    nx = size(Ad, 1); nu = size(Bd, 2);
    phi = zeros(N*nx, nx); gam = zeros(N*nx, N*nu);
    for i = 1:N
        r = (i-1)*nx + (1:nx);
        phi(r, :) = Ad^i;
        for j = 1:i
            c = (j-1)*nu + (1:nu);
            gam(r, c) = Ad^(i-j) * Bd;
        end
    end
    om = [];
    for i = 1:N-1, om = blkdiag(om, Q); end
    om = blkdiag(om, P);
    ps = [];
    for i = 1:N, ps = blkdiag(ps, R); end
    G = 2 * (ps + gam' * om * gam);
    F = 2 * gam' * om * phi;
    K = -(G \ F);
end

function [xH, uH, yH, tH] = qpRun(res, cfg, N, x0, simT, Ts)
    [phi, gam, G, F, ~] = buildMF(res.Ad, res.Bd, N, cfg.penalMatrices.P, ...
                                  cfg.penalMatrices.Q, cfg.penalMatrices.R);
    [xH, uH, yH, tH] = simulateAndPlotMPC_QP(res.Ad, res.Bd, res.Cd, G, F, ...
        res.constrained.Jqp, res.constrained.cvec, res.constrained.W, x0, ...
        res.refSchedule, res.xInf, res.uInf, simT, Ts);
end

function [A, B, d, C, D] = ioPolys(ioFile, Ts)
    cfg = jsondecode(fileread(ioFile)); phys = cfg.physical; %#ok<NASGU>
    num = resolveJsonSSModel(cfg.transferFunction.num, cfg.physical);
    den = resolveJsonSSModel(cfg.transferFunction.den, cfg.physical);
    tfd = c2d(tf(num(:).', den(:).'), Ts, 'zoh');
    [numd, dend] = tfdata(tfd, 'v');
    dend = dend / dend(1);
    first = find(abs(numd) > 1e-12, 1, 'first');
    d = first - 2;
    B = numd(first:end) / dend(1);
    A = dend;
    C = cfg.ioMPC.C(:).';
    D = cfg.ioMPC.D(:).';
end

function [R, S, T, gam] = rstPolys(A, B, C, D, d, hp, lam)
    hi = d + 1; hc = hp - d;
    dio = solveDiophantineIO(A, B, C, D, d, hi, hp, hc);
    [R, S, T, gam] = computeRST_IO(dio, C, d, hi, hp, hc, lam);
end

function rho = ioRho(A, B, D, d, R, S)
    % closed-loop characteristic polynomial: A*R*D + z^-d * B*S  (coeffs in z^-1)
    m = max(0, -d);
    pr = [zeros(1, m) conv(conv(A, R), D)];
    pb = [zeros(1, m + d) conv(B, S)];
    n = max(numel(pr), numel(pb));
    pr = [pr zeros(1, n - numel(pr))];
    pb = [pb zeros(1, n - numel(pb))];
    rho = max(abs(roots(fliplr(pr + pb))));
end

function [y, u] = ioClosed(A, B, D, d, R, S, T, w, sat)
    if isempty(sat), sat = []; end
    n = numel(w) - 1;
    y = zeros(1, n+1); u = zeros(1, n+1);
    RD = conv(R, D);
    for k = 1:n+1
        yy = 0;
        for i = 1:numel(A)-1, yy = yy - A(i+1) * pv(y, k-i); end
        for i = 0:numel(B)-1, yy = yy + B(i+1) * pv(u, k-d-1-i); end
        y(k) = yy;
        uu = 0;
        for i = 1:numel(RD)-1, uu = uu - RD(i+1) * pv(u, k-i); end
        for i = 0:numel(S)-1,   uu = uu - S(i+1)  * pv(y, k-i); end
        for i = 0:numel(T)-1,   uu = uu + T(i+1)  * pv(w, k-i); end
        uu = uu / RD(1);
        if ~isempty(sat), uu = min(max(uu, sat(1)), sat(2)); end
        u(k) = uu;
    end
end

function v = pv(x, k)
    if k >= 1, v = x(k); else, v = 0; end
end

function w = wOf(refTab, Ts, simT)
    n = round(simT/Ts);
    w = zeros(1, n+1);
    for k = 1:n+1
        idx = find(round(refTab(:,1)/Ts) <= (k-1), 1, 'last');
        if isempty(idx), idx = 1; end
        w(k) = refTab(idx, 2);
    end
end

function t = tOf(simT, Ts)
    t = (0:round(simT/Ts)) * Ts;
end

function m = segs(t, y, refTab, Ts)
    % harness convention: per reference segment, 2 % band, ts = t(out+1)
    n = numel(y);
    st = round(refTab(:,1)/Ts);
    m = struct('os',NaN,'ts',NaN,'ess',NaN);
    m = repmat(m, size(refTab,1), 1);
    for i = 1:size(refTab,1)
        a = st(i) + 1;
        if i < numel(st), b = st(i+1); else, b = n; end
        if b <= a, continue; end
        yy = y(a:b); r = refTab(i,2); y0 = y(a);
        mm = m(i);
        mm.ess = r - yy(end);
        dy = r - y0;
        if abs(dy) > 1e-9
            yn = (yy - y0)/dy;
            mm.os = max(0, (max(yn) - 1)*100);
            band = 0.02*abs(dy);
            outb = find(abs(yy - r) > band, 1, 'last');
            tt = (0:numel(yy)-1)*Ts;
            if isempty(outb), mm.ts = 0; elseif outb == numel(yy), mm.ts = NaN; else, mm.ts = tt(outb+1); end
        else
            band = max(0.02*max(abs(yy - r)), 1e-9);
            outb = find(abs(yy - r) > band, 1, 'last');
            if isempty(outb), mm.ts = 0; else, mm.ts = NaN; end
        end
        m(i) = mm;
    end
end

function segReport(tag, t, y, u, refTab, Ts, umax)
    m = segs(t, y, refTab, Ts);
    w = wOf(refTab, Ts, (numel(y)-1)*Ts);
    n = min([numel(y) numel(u)+1 numel(w)]);
    nseg = size(refTab,1);
    fprintf('%s\n', tag);
    for i = 1:nseg
        a = round(refTab(i,1)/Ts) + 1;
        if i < nseg, b = round(refTab(i+1,1)/Ts); else, b = numel(y); end
        if b < a, b = a; end
        fprintf('          segment %d:  os = %.2f %%   ts(2%%) = %.2f s   ess = %.4f   peak y = %.4f\n', ...
            i, m(i).os, m(i).ts, m(i).ess, max(y(a:b)));
    end
    fprintf('          peak|u| = %.4f   max|du| = %.4f   samples |u| > %.4g : %d   IAE = %.2f   y(end) = %.4f\n', ...
        max(abs(u)), max(abs(diff(u))), umax, sum(abs(u) > umax + 1e-9), ...
        sum(abs(w(1:n) - y(1:n)))*Ts, y(end));
end

function p = perturbPlant(ssFile, ~, fac, Ts)
    % same structure, different physical parameters (harness perturb())
    cfg = jsondecode(fileread(ssFile));
    phys = cfg.physical;
    fn = fieldnames(fac);
    for i = 1:numel(fn)
        phys.(fn{i}) = phys.(fn{i}) * fac.(fn{i});
    end
    A = resolveJsonSSModel(cfg.stateSpace.A, phys);
    B = resolveJsonSSModel(cfg.stateSpace.B, phys);
    C = resolveJsonSSModel(cfg.stateSpace.C, phys);
    sd = c2d(ss(A, B, C, 0), Ts);
    p.Ad = sd.A; p.Bd = sd.B; p.Cd = sd.C;
end

function off = distSS(res, Adp, Bdp, Cdp, x0, td, vd, Ts, simT, refTab)
    n = round(simT/Ts); x = x0(:); y = zeros(1, n+1);
    K = res.KMPC(1,:);
    for k = 1:n
        kref = find([res.refSchedule.sampleStep] <= k-1, 1, 'last');
        if isempty(kref), kref = 1; end
        xi = res.xInf; ui = res.uInf;
        if iscell(xi), xi = xi{kref}; ui = ui{kref}; end
        u = ui + K*(x - xi);
        if k*Ts > td, u = u + vd; end
        x = Adp*x + Bdp*u;
        y(k+1) = Cdp*x;
    end
    off = refTab(end,2) - y(end);
end
