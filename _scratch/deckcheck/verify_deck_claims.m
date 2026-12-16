function verify_deck_claims()
%VERIFY_DECK_CLAIMS  Re-computes the numbers printed in the two presentations
% using ONLY the shipped src/ code (runMPCStudy, simulateAndPlotMPC,
% simulateAndPlotMPC_QP, runMPCStudyIO) plus local G/F builders.
% Compare with LONG deck S07, S09, S15, S16, S17, S21-S23, S25, S27 and SHORT S05-S12.

root = fileparts(fileparts(fileparts(mfilename('fullpath'))));   % .../mlrc_mpc
SRC  = fullfile(root, 'src');
TMP  = fullfile(root, '_scratch', 'deckcheck');
addpath(genpath(fullfile(SRC, 'helpers')));
set(0, 'DefaultFigureVisible', 'off');
warning('off', 'all');

labSS = fullfile(SRC, 'laboratory', 'laboratory_ss.json');
labIO = fullfile(SRC, 'laboratory', 'laboratory_io.json');
prjSS = fullfile(SRC, 'project', 'project_ss.json');
prjIO = fullfile(SRC, 'project', 'project_io.json');

%% ================= LABORATORY =================
TsL = 0.02; simL = 2; NL = 3;
fprintf('\n########## LABORATORY (Ts=0.02, N=3, 2 s) ##########\n');

% --- unconstrained, coded refs 100 -> 200, x0 = [0;0]  (LONG S15 row 1)
ru = runMPCStudy(TsL, simL, [0;0], labSS, "unconstrained", "coded", NL);
K1 = ru.KMPC(1, :);
rho = max(abs(eig(ru.Ad + ru.Bd * ru.KMPC(1, :))));
fprintf('[L-S09] K1 = [%.4f %.4f]   rho = %.5f   (deck -11.90 -1.899 / 0.209)\n', ...
        K1(1), K1(2), rho);
t = ru.unconstrained.t; y = ru.unconstrained.yHist(1, :); uu = ru.unconstrained.uHist;
report('L-S15 SS-MPC unc', t, y, ru.refSchedule, uu, 15, simL);
printInf(ru.uInf, 'uInf coded');

% --- constrained (QP), same refs / x0  (LONG S15 row 2)  <- absolute-U fix check
rc = runMPCStudy(TsL, simL, [0;0], labSS, "constrained", "coded", NL);
cfgL = jsondecode(fileread(labSS));
[phiL, gamL, GL, FL, ~] = buildMF(ru.Ad, ru.Bd, NL, cfgL.penalMatrices.P, ...
                                 cfgL.penalMatrices.Q, cfgL.penalMatrices.R);
[xH, uH, yH, tq] = simulateAndPlotMPC_QP(ru.Ad, ru.Bd, ru.Cd, GL, FL, ...
        rc.constrained.Jqp, rc.constrained.cvec, rc.constrained.W, [0;0], ...
        rc.refSchedule, rc.xInf, rc.uInf, simL, TsL);
report('L-S15 SS-MPC+QP', tq, yH(1,:), rc.refSchedule, uH, 15, simL);

% --- regulation from x0 = [2; 100] to origin (LONG S16)
rqU = runMPCStudy(TsL, simL, [2;100], labSS, "unconstrained", "zero", NL);
rqC = runMPCStudy(TsL, simL, [2;100], labSS, "constrained", "zero", NL);
tq = rqU.unconstrained.t;
report('L-S16 unc  x0->0', tq, rqU.unconstrained.yHist(1,:), zeros(1,numel(tq)), ...
       rqU.unconstrained.uHist, 15, simL);
[xH2, uH2, yH2, tq2] = simulateAndPlotMPC_QP(ru.Ad, ru.Bd, ru.Cd, GL, FL, ...
        rqC.constrained.Jqp, rqC.constrained.cvec, rqC.constrained.W, [2;100], ...
        rqC.refSchedule, rqC.xInf, rqC.uInf, simL, TsL);
report('L-S16 QP   x0->0', tq2, yH2(1,:), zeros(1,numel(tq2)), uH2, 15, simL);

% --- GPC as shipped: hp=3, lambda=0.8, refs 10 -> 20  (LONG S17)
ioL = runMPCStudyIO(TsL, simL, labIO, "coded");
fprintf('S(1) = %.4f   T(1) = %.4f   (deck 0.5396 / 0.5396)\n', sum(ioL.S), sum(ioL.T));
report('L-S17 GPC 10->20', ioL.t, ioL.yHist, ioL.wHist, ioL.uHist, 15, simL);
fprintf('   final |y-w| = %.2e   (deck ~1e-9)\n', abs(ioL.yHist(end) - ioL.wHist(end)));

% --- GPC on the SS reference 100 -> 200 (LONG S15 row 3) : temp config
cfgLIO = jsondecode(fileread(labIO));
cfgLIO.constraints.referencesCoded = {[0.0 100]; [1.0 200]};
fioL2 = fullfile(TMP, 'tmp_lab_io_100_200.json');
writeJson(fioL2, cfgLIO);
ioL2 = runMPCStudyIO(TsL, simL, fioL2, "coded");
report('L-S15 GPC 100->200', ioL2.t, ioL2.yHist, ioL2.wHist, ioL2.uHist, 15, simL);

% --- GPC + plain saturation (deck uses this; src/ has none) (LONG S15 row 4)
uSat = min(max(ioL2.uHist, -15), 15);
ySat = simLTI(ru.Ad, ru.Bd, ru.Cd, uSat(1:end-1), [0;0]);
report('L-S15 GPC+sat', ioL2.t, ySat, ioL2.wHist, uSat(1:end-1), 15, simL);

% --- disturbance -1 V at 0.5 s (deck SHORT S10 / LONG S25)
[yD, uD] = simSSdistLab(ru, simL, TsL, 0.5, -1.0);
fprintf('[L-S25] SS-MPC final y = %.4f  (offset %.4f; deck 99.4916 / 0.508)\n', ...
        yD(end), 100 - yD(end));
ioD = runMPCStudyIOMutated(labIO, TsL, simL, 0.5, -1.0, 'input');
fprintf('[L-S25] GPC  final y = %.4f  (offset %.4f; deck 100.0000 / 0.000)\n', ...
        ioD.yHist(end), 100 - ioD.yHist(end));

% --- SS vs I/O model equivalence + DC gain (LONG S07, S05)
cfgLioNum = resolveJsonSSModel(cfgLIO.transferFunction.num, cfgLIO.physical);
cfgLioDen = resolveJsonSSModel(cfgLIO.transferFunction.den, cfgLIO.physical);
dMatch = modelMatch(ru.ssc, tf(cfgLioNum(:).', cfgLioDen(:).'), TsL, 2);
fprintf('[L-S07] max |step(SS) - step(IO)| = %.2e   (deck 3e-13)\n', dMatch);
fprintf('[L-S05] DC gain = %.6f   (deck 33.639907)\n', dcgain(ru.ssc));

%% ================= PROJECT =================
TsP = 0.01; simP = 30;
fprintf('\n########## PROJECT (Ts=0.01, 30 s, refs 20 -> 50 at 15 s) ##########\n');

% --- repo tuning as shipped: Q = P = diag(0,0,1e-3), R = 0.2, N = 10 (LONG S09/S21)
for Nv = [10 100]
    rp = runMPCStudy(TsP, simP, [0;0;0], prjSS, "unconstrained", "coded", Nv);
    rhp = max(abs(eig(rp.Ad + rp.Bd * rp.KMPC(1, :))));
    fprintf('[P-S09] N=%3d  max|K1| = %.3e   rho = %.5f   (deck N=10: 3.7e-6 / 0.99755)\n', ...
            Nv, max(abs(rp.KMPC(1,:))), rhp);
    if Nv == 10
        t10 = rp.unconstrained.t; y10 = rp.unconstrained.yHist(1,:);
        report('P-S21 repo unc N=10', t10, y10, rp.refSchedule, ...
               rp.unconstrained.uHist, 80, simP);
        fprintf('   y(30 s) = %.4f   (deck 49.2339)\n', y10(end));
        printInf(rp.uInf, 'uInf coded');
        cfgP = jsondecode(fileread(prjSS));
        [phiP, gamP, GP, FP, ~] = buildMF(rp.Ad, rp.Bd, 10, cfgP.penalMatrices.P, ...
                                          cfgP.penalMatrices.Q, cfgP.penalMatrices.R);
    end
end

% --- re-tuned: Q = P = diag(0,100,0), R = 0.2, N = 100  (LONG S09/S22)
cfgT = jsondecode(fileread(prjSS));
cfgT.penalMatrices.Q = diag([0 100 0]); cfgT.penalMatrices.P = diag([0 100 0]);
fSST = fullfile(TMP, 'tmp_prj_ss_tuned.json');
writeJson(fSST, cfgT);
rt = runMPCStudy(TsP, simP, [0;0;0], fSST, "unconstrained", "coded", 100);
K1t = rt.KMPC(1,:);
rht = max(abs(eig(rt.Ad + rt.Bd * rt.KMPC(1, :))));
fprintf('[P-S09] re-tuned N=100 K1 = [%.2f %.2f %.2f]  rho = %.4f  (deck -0.58 -11.52 -20.59 / 0.9844)\n', ...
        K1t(1), K1t(2), K1t(3), rht);
report('P-S22 SS-MPC retuned', rt.unconstrained.t, rt.unconstrained.yHist(1,:), ...
       [20 20*ones(1,1499) 50*ones(1,1501)], rt.unconstrained.uHist, 80, simP);

% --- QP with shipped +-80 bounds, re-tuned weights (LONG S21 / S23 last row)
rcT = runMPCStudy(TsP, simP, [0;0;0], fSST, "constrained", "coded", 100);
[phiT, gamT, GT, FT, ~] = buildMF(rt.Ad, rt.Bd, 100, cfgT.penalMatrices.P, ...
                                 cfgT.penalMatrices.Q, cfgT.penalMatrices.R);
[xH3, uH3, yH3, tq3] = simulateAndPlotMPC_QP(rt.Ad, rt.Bd, rt.Cd, GT, FT, ...
        rcT.constrained.Jqp, rcT.constrained.cvec, rcT.constrained.W, [0;0;0], ...
        rcT.refSchedule, rcT.xInf, rcT.uInf, simP, TsP);
report('P-S23 QP +-80', tq3, yH3(1,:), [20 20*ones(1,1499) 50*ones(1,1501)], uH3, 80, simP);
fprintf('   y(30 s) = %.4f   (deck 34.8144)\n', yH3(1,end));

% --- QP with theme bounds 0..120 (LONG S23)
cfgTh = cfgT;
cfgTh.constraints.u_min = 0; cfgTh.constraints.u_max = cfgTh.physical.Te_max;
cfgTh.constraints.y_min = cfgTh.physical.ww_min; cfgTh.constraints.y_max = cfgTh.physical.ww_max;
fSSTh = fullfile(TMP, 'tmp_prj_ss_theme.json');
writeJson(fSSTh, cfgTh);
rcTh = runMPCStudy(TsP, simP, [0;0;0], fSSTh, "constrained", "coded", 100);
[xH4, uH4, yH4, tq4] = simulateAndPlotMPC_QP(rt.Ad, rt.Bd, rt.Cd, GT, FT, ...
        rcTh.constrained.Jqp, rcTh.constrained.cvec, rcTh.constrained.W, [0;0;0], ...
        rcTh.refSchedule, rcTh.xInf, rcTh.uInf, simP, TsP);
report('P-S23 QP 0-120', tq4, yH4(1,:), [20 20*ones(1,1499) 50*ones(1,1501)], uH4, 120, simP);

% --- GPC as shipped: hp=100, lambda=1, refs 20 -> 50 (LONG S22 / S11)
ioP = runMPCStudyIO(TsP, simP, prjIO, "coded");
fprintf('S(1) = %.4f   T(1) = %.4f   (deck 0.9574 / 0.9574)\n', sum(ioP.S), sum(ioP.T));
report('P-S22 GPC', ioP.t, ioP.yHist, ioP.wHist, ioP.uHist, 120, simP);

% --- GPC + plain saturation at theme bounds (deck LONG S23 row 2)
uSatP = min(max(ioP.uHist, 0), 120);
ySatP = simLTI(rt.Ad, rt.Bd, rt.Cd, uSatP(1:end-1), [0;0;0]);
report('P-S23 GPC+sat', ioP.t, ySatP, ioP.wHist, uSatP(1:end-1), 120, simP);

% --- disturbance -10 N m at 7.5 s (SHORT S10 / LONG S25)
[yDP, ~] = simSSdistProject(rt, simP, TsP, 7.5, -10);
fprintf('[P-S25] re-tuned SS-MPC final y = %.4f (offset %.4f; deck 19.5409 / 0.459)\n', ...
        yDP(end), 20 - yDP(end));
ioP2 = runMPCStudyIOMutated(prjIO, TsP, simP, 7.5, -10, 'input');
fprintf('[P-S25] GPC final y = %.4f (offset %.4f; deck 20.0000 / 0.000)\n', ...
        ioP2.yHist(end), 20 - ioP2.yHist(end));

% --- SS vs IO model equivalence (LONG S07)
cfgPIO = jsondecode(fileread(prjIO));
nPIO = resolveJsonSSModel(cfgPIO.transferFunction.num, cfgPIO.physical);
dPIO = resolveJsonSSModel(cfgPIO.transferFunction.den, cfgPIO.physical);
dMatchP = modelMatch(rt.ssc, tf(nPIO(:).', dPIO(:).'), TsP, 30);
fprintf('[P-S07] max |step(SS) - step(IO)| = %.2e   (deck 2.2e-13)\n', dMatchP);
fprintf('[P-S06] DC gain = %.6f   omega_n = %.4f rad/s\n', dcgain(rt.ssc), ...
        max(abs(imag(eig(rt.ssc.A)))));
fprintf('\nDone.\n');
end

% =====================================================================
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

function writeJson(fn, s)
    fid = fopen(fn, 'w'); fwrite(fid, jsonencode(s, 'PrettyPrint', true)); fclose(fid);
end

function printInf(uInf, tag)
    if ~iscell(uInf), uInf = {uInf}; end
    v = cellfun(@(z) z, uInf, 'UniformOutput', false);
    fprintf('%s:', tag);
    for k = 1:numel(v), fprintf(' %.4f', v{k}); end
    fprintf('\n');
end

function report(tag, t, y, r, u, umax, simT)
    if isstruct(r), r = refVec(r, numel(t), t(2) - t(1)); end
    y = y(:).'; r = r(:).'; u = u(:).';
    n = min([numel(y) numel(r)]);
    tv = t(:).';
    y = y(1:n); r = r(1:n); tt = tv(1:n);
    if numel(u) < n - 1, u = [u zeros(1, n-1-numel(u))]; end
    du = abs(diff(u));
    % find reference steps
    dref = diff(r);
    stepIdx = find(abs(dref) > 1e-9) + 1;
    fprintf('--- %s ---\n', tag);
    if isempty(stepIdx)
        amp = max(max(abs(y - r)));  band = 0.02 * amp;
        bad = find(abs(y - r) > band, 1, 'last');
        tsr = 0;
        if ~isempty(bad), tsr = (bad - 1) * (tt(2) - tt(1)); end
        fprintf('   regulation to %.4g : settling(2%%) %.2f s   max y %.4f   min y %.4f\n', ...
                r(1), tsr, max(y), min(y));
    end
    prev = r(1);
    for s = 1:numel(stepIdx)
        i0 = stepIdx(s); r0 = prev; r1 = r(i0);
        seg = i0:n;
        if abs(seg(end) - i0) * (t(2)-t(1)) < 0.2, continue; end
        yseg = y(seg);
        over = (max(yseg) - r1) / abs(r1 - r0) * 100;
        band = 0.02 * abs(r1 - r0);
        bad = find(abs(yseg - r1) > band, 1, 'last');
        if isempty(bad), ts = 0; else ts = (seg(bad) - 1) * (t(2)-t(1)) - (i0-1)*(t(2)-t(1)); end
        if ts < 0, ts = 0; end
        fprintf('   step %.4g -> %.4g at t=%.2f s :  overshoot %.2f %%   settling(2%%) %.2f s   peak y %.4f\n', ...
                r0, r1, tt(i0), max(over, 0), ts, max(yseg));
        prev = r1;
    end
    iae = trapz(tt(1:min(n, numel(tt))), abs(y - r));
    fprintf('   peak |u| = %.4f   max |du| = %.4f   samples |u| > %.4g : %d   IAE = %.2f   y(end) = %.4f\n', ...
            max(abs(u)), max(du), umax, sum(abs(u) > umax + 1e-9), iae, y(end));
end

function y = simLTI(Ad, Bd, Cd, u, x0)
    n = numel(u); x = x0(:); y = zeros(1, n+1); y(1) = Cd * x;
    for k = 1:n
        x = Ad * x + Bd * u(k);
        y(k+1) = Cd * x;
    end
end

function [y, u] = simSSdistLab(ru, simT, Ts, td, vd)
    n = round(simT / Ts); x = [0;0]; y = zeros(1, n+1); u = zeros(1, n);
    K = ru.KMPC(1, :);
    for k = 1:n
        kref = find([ru.refSchedule.sampleStep] <= k-1, 1, 'last');
        if isempty(kref), kref = 1; end
        xi = ru.xInf; ui = ru.uInf;
        if iscell(xi), xi = xi{kref}; ui = ui{kref}; end
        u(k) = ui + K * (x - xi);
        if k * Ts > td, u(k) = u(k) + vd; end
        x = ru.Ad * x + ru.Bd * u(k);
        y(k+1) = ru.Cd * x;
    end
end

function [y, u] = simSSdistProject(rt, simT, Ts, td, vd)
    n = round(simT / Ts); x = [0;0;0]; y = zeros(1, n+1); u = zeros(1, n);
    K = rt.KMPC(1, :);
    for k = 1:n
        kref = find([rt.refSchedule.sampleStep] <= k-1, 1, 'last');
        if isempty(kref), kref = 1; end
        xi = rt.xInf; ui = rt.uInf;
        if iscell(xi), xi = xi{kref}; ui = ui{kref}; end
        u(k) = ui + K * (x - xi);
        if k * Ts > td, u(k) = u(k) + vd; end
        x = rt.Ad * x + rt.Bd * u(k);
        y(k+1) = rt.Cd * x;
    end
end

function io = runMPCStudyIOMutated(jsonFile, Ts, simT, td, vd, kind)
% RST loop with an additive input disturbance (deck LONG S25 story).
    cfg  = jsondecode(fileread(jsonFile)); phys = cfg.physical;
    num  = resolveJsonSSModel(cfg.transferFunction.num, phys);
    den  = resolveJsonSSModel(cfg.transferFunction.den, phys);
    tfd  = c2d(tf(num(:).', den(:).'), Ts, 'zoh');
    [numd, dend] = tfdata(tfd, 'v');
    numd = numd / dend(1); A = dend / dend(1);
    f = find(abs(numd) > 1e-12, 1, 'first'); d = f - 2; B = numd(f:end);
    C = cfg.ioMPC.C(:).'; Dp = cfg.ioMPC.D(:).';
    hp = cfg.ioMPC.hp; lam = cfg.ioMPC.lambda;
    hi = d + 1; hc = hp - d;
    dio = solveDiophantineIO(A, B, C, Dp, d, hi, hp, hc);
    [R, S, T, gam] = computeRST_IO(dio, C, d, hi, hp, hc, lam);
    refSched = resolveJsonSSModel(cfg.constraints.referencesCoded, phys, Ts);
    n = round(simT / Ts); tt = (0:n) * Ts;
    w = zeros(1, n+1);
    for k = 1:n+1
        idx = find([refSched.sampleStep] <= (k-1), 1, 'last');
        if isempty(idx), idx = 1; end
        w(k) = refSched(idx).value;
    end
    u = zeros(1, n+1); y = zeros(1, n+1);
    RD = conv(R, Dp);
    for k = 1:n+1
        yy = 0;
        for i = 1:numel(A)-1, yy = yy - A(i+1) * pastv(y, k-i); end
        for i = 0:numel(B)-1, yy = yy + B(i+1) * pastv(u, k-d-1-i); end
        if k*Ts > td && strcmp(kind,'input'), yy = yy + vd; end
        y(k) = yy;
        uu = 0;
        for i = 1:numel(RD)-1, uu = uu - RD(i+1) * pastv(u, k-i); end
        for i = 0:numel(S)-1,   uu = uu - S(i+1)  * pastv(y, k-i); end
        for i = 0:numel(T)-1,   uu = uu + T(i+1)  * pastv(w, k-i); end
        u(k) = uu / RD(1);
    end
    io = struct('t', tt, 'uHist', u, 'yHist', y, 'wHist', w, 'S', S, 'T', T, 'gamma', gam);
end

function v = pastv(x, k)
    if k >= 1, v = x(k); else, v = 0; end
end

function r = refVec(refSched, n, dt) %#ok<INUSD>
    steps = [refSched.sampleStep];
    vals  = vertcat(refSched.value);
    r = zeros(1, n);
    for k = 1:n
        idx = find(steps <= (k - 1), 1, 'last');
        if isempty(idx), idx = 1; end
        r(k) = vals(idx, 1);
    end
end

function dd = modelMatch(ssys, tfsys, Ts, T)
    tt = 0:Ts:T;
    ys = step(ssys, tt); yt = step(tfsys, tt);
    dd = max(abs(ys(:) - yt(:)));
end
