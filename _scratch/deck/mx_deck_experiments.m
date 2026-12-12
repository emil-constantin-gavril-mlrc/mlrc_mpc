function mx_deck_experiments()
%MX_DECK_EXPERIMENTS  Re-runs every studied controller (SS-MPC unconstrained,
% SS-MPC constrained/QP, I/O-MPC/GPC) on the laboratory DC motor and the
% project drivetrain, using the repository helpers and JSON configs, and
% exports time series + metrics to deck_data.json for the presentation.
%
% Run from anywhere:  run('<repo>/_scratch/deck/mx_deck_experiments.m')

here = fileparts(mfilename('fullpath'));
root = fileparts(fileparts(here));
src  = fullfile(root, 'src');
addpath(genpath(fullfile(src, 'helpers')));
set(0, 'DefaultFigureVisible', 'off');
warning('off', 'optim:quadprog:HessianNotSym');

out = struct();

%% ======================== LABORATORY (DC motor) ========================
lab = loadStudy(fullfile(src, 'laboratory', 'laboratory_ss.json'), ...
                fullfile(src, 'laboratory', 'laboratory_io.json'), 0.02);
lab.sim_T = 2;  lab.N = 3;
lab.x0z   = [2; 100];
refLab    = refSched([0 100; 1 200], lab.Ts);
refZero   = refSched([0 0], lab.Ts);

out.lab.model = modelInfo(lab);

% --- SS scenarios (exactly the four menu scenarios of src/main.m)
out.lab.ss_unc_zero = simSS(lab, lab.N, lab.x0z,  refZero, lab.sim_T, false);
out.lab.ss_unc_ref  = simSS(lab, lab.N, [0;0],    refLab,  lab.sim_T, false);
out.lab.ss_con_zero = simSS(lab, lab.N, lab.x0z,  refZero, lab.sim_T, true);
out.lab.ss_con_ref  = simSS(lab, lab.N, [0;0],    refLab,  lab.sim_T, true);

% --- I/O-MPC: JSON settings (hp=3, lambda=0.8) on the JSON ref (10->20) and on the SS ref
refLabIO = refSched([0 10; 1 20], lab.Ts);
out.lab.io_json = simIO(lab, lab.hp, lab.lambda, refLabIO, lab.sim_T);
out.lab.io_ref  = simIO(lab, lab.hp, lab.lambda, refLab,   lab.sim_T);

% --- sweeps
out.lab.sweep_ss_N      = sweepSS_N(lab, [1 2 3 5 10 20], refLab, lab.sim_T);
out.lab.sweep_ss_R      = sweepSS_R(lab, lab.N, [0.002 0.02 0.2 2 20], refLab, lab.sim_T);
out.lab.sweep_io_lambda = sweepIO_lambda(lab, lab.hp, [0.01 0.1 0.8 5 20], refLab, lab.sim_T);
out.lab.sweep_io_hp     = sweepIO_hp(lab, [2 3 5 10 20], lab.lambda, refLab, lab.sim_T);

% --- robustness: input disturbance and parameter mismatch
distLab = struct('t', 0.5, 'val', -1.0);                  % -1 V on the armature at 0.5 s
out.lab.rob_dist_ss = simSS(lab, lab.N, [0;0], refLab, lab.sim_T, false, [], distLab);
out.lab.rob_dist_io = simIO(lab, lab.hp, lab.lambda, refLab, lab.sim_T, [], distLab);
plantLab = perturb(lab, struct('J', 1.3, 'R', 1.2));       % +30 % J, +20 % R
out.lab.rob_mis_ss = simSS(lab, lab.N, [0;0], refLab, lab.sim_T, false, plantLab);
out.lab.rob_mis_io = simIO(lab, lab.hp, lab.lambda, refLab, lab.sim_T, plantLab);

% --- I/O-MPC with plain actuator saturation (no constraint handling in GPC)
out.lab.io_ref_sat = simIO(lab, lab.hp, lab.lambda, refLab, lab.sim_T, [], [], [lab.umin lab.umax]);

%% ======================== PROJECT (drivetrain) =========================
prj = loadStudy(fullfile(src, 'project', 'project_ss.json'), ...
                fullfile(src, 'project', 'project_io.json'), 0.01);
prj.sim_T = 30;  prj.N = 10;
prj.x0    = [0; 10; 0];
refPrj    = refSched([0 20; 15 50], prj.Ts);
refPrjZ   = refSched([0 0], prj.Ts);

out.prj.model = modelInfo(prj);

out.prj.ss_unc_zero = simSS(prj, prj.N, prj.x0, refPrjZ, prj.sim_T, false);
out.prj.ss_unc_ref  = simSS(prj, prj.N, prj.x0, refPrj,  prj.sim_T, false);
out.prj.ss_con_zero = simSS(prj, prj.N, prj.x0, refPrjZ, prj.sim_T, true);
out.prj.ss_con_ref  = simSS(prj, prj.N, prj.x0, refPrj,  prj.sim_T, true);
% same initial condition as I/O (zero) for a like-for-like comparison
out.prj.ss_unc_ref0 = simSS(prj, prj.N, [0;0;0], refPrj, prj.sim_T, false);
out.prj.ss_con_ref0 = simSS(prj, prj.N, [0;0;0], refPrj, prj.sim_T, true);

out.prj.io_ref = simIO(prj, prj.hp, prj.lambda, refPrj, prj.sim_T);

out.prj.sweep_ss_N      = sweepSS_N(prj, [3 5 10 20 50], refPrj, prj.sim_T, [0;0;0]);
out.prj.sweep_io_lambda = sweepIO_lambda(prj, prj.hp, [0.01 0.1 1 10 100], refPrj, prj.sim_T);
out.prj.sweep_io_hp     = sweepIO_hp(prj, [10 25 50 100 200], prj.lambda, refPrj, prj.sim_T);

distPrj = struct('t', 7.5, 'val', -10);                    % -10 N m torque loss at 7.5 s
out.prj.rob_dist_ss = simSS(prj, prj.N, [0;0;0], refPrj, prj.sim_T, false, [], distPrj);
out.prj.rob_dist_io = simIO(prj, prj.hp, prj.lambda, refPrj, prj.sim_T, [], distPrj);
plantPrj = perturb(prj, struct('mv', 1.25, 'kf', 0.8));    % +25 % vehicle mass, -20 % shaft stiffness
out.prj.rob_mis_ss = simSS(prj, prj.N, [0;0;0], refPrj, prj.sim_T, false, plantPrj);
out.prj.rob_mis_io = simIO(prj, prj.hp, prj.lambda, refPrj, prj.sim_T, plantPrj);

% --- re-tuned SS-MPC: weight on wheel speed, horizon = 1 s (same as GPC hp = 100)
pt = prj; pt.Q = diag([0 100 0]); pt.P = pt.Q; pt.R = 0.2; Nt = 100;
out.prj.tuned = struct('Q', pt.Q, 'P', pt.P, 'R', pt.R, 'N', Nt);
out.prj.sst_unc_ref = simSS(pt, Nt, [0;0;0], refPrj, prj.sim_T, false);
out.prj.sst_con_ref = simSS(pt, Nt, [0;0;0], refPrj, prj.sim_T, true);           % repo limits +-80 N m
ptTh = pt; ptTh.umin = 0; ptTh.umax = pt.phys.Te_max; ptTh.ymin = pt.phys.ww_min; ptTh.ymax = pt.phys.ww_max;
out.prj.sst_con_theme = simSS(ptTh, Nt, [0;0;0], refPrj, prj.sim_T, true);    % theme limits 0..120 N m
out.prj.io_ref_sat = simIO(ptTh, prj.hp, prj.lambda, refPrj, prj.sim_T, [], [], [ptTh.umin ptTh.umax]);
out.prj.sweep_sst_N = sweepSS_N(pt, [10 25 50 100 200], refPrj, prj.sim_T, [0;0;0]);
out.prj.rob_dist_sst = simSS(pt, Nt, [0;0;0], refPrj, prj.sim_T, false, [], distPrj);
out.prj.rob_mis_sst  = simSS(pt, Nt, [0;0;0], refPrj, prj.sim_T, false, plantPrj);

%% ------------------------------------------------------------- export
fn = fullfile(here, 'deck_data.json');
fid = fopen(fn, 'w');
fwrite(fid, jsonencode(out, 'PrettyPrint', true));
fclose(fid);
fprintf('wrote %s\n', fn);
end

% =====================================================================
%                               MODELS
% =====================================================================
function s = loadStudy(ssFile, ioFile, Ts)
cfg  = jsondecode(fileread(ssFile));
cio  = jsondecode(fileread(ioFile));
s.cfg = cfg; s.cio = cio; s.Ts = Ts; s.phys = cfg.physical;
s.A = resolveJsonSSModel(cfg.stateSpace.A, s.phys);
s.B = resolveJsonSSModel(cfg.stateSpace.B, s.phys);
s.C = resolveJsonSSModel(cfg.stateSpace.C, s.phys);
sd  = c2d(ss(s.A, s.B, s.C, 0), Ts);
s.Ad = sd.A; s.Bd = sd.B; s.Cd = sd.C;
s.P = cfg.penalMatrices.P; s.Q = cfg.penalMatrices.Q; s.R = cfg.penalMatrices.R;
s.umin = cfg.constraints.u_min; s.umax = cfg.constraints.u_max;
s.ymin = cfg.constraints.y_min; s.ymax = cfg.constraints.y_max;
s.hp = cio.ioMPC.hp; s.lambda = cio.ioMPC.lambda;
s.Cpol = cio.ioMPC.C(:).'; s.Dpol = cio.ioMPC.D(:).';
[s.Aio, s.Bio, s.d] = ioPoly(cio, s.phys, Ts);
end

function p = perturb(s, fac)
% plant with modified physical parameters (same structure, same Ts)
phys = s.phys;
fn = fieldnames(fac);
for i = 1:numel(fn); phys.(fn{i}) = phys.(fn{i}) * fac.(fn{i}); end
A = resolveJsonSSModel(s.cfg.stateSpace.A, phys);
B = resolveJsonSSModel(s.cfg.stateSpace.B, phys);
C = resolveJsonSSModel(s.cfg.stateSpace.C, phys);
sd = c2d(ss(A, B, C, 0), s.Ts);
p.Ad = sd.A; p.Bd = sd.B; p.Cd = sd.C;
end

function [A, B, d] = ioPoly(cio, phys, Ts)
num = resolveJsonSSModel(cio.transferFunction.num, phys);
den = resolveJsonSSModel(cio.transferFunction.den, phys);
tfd = c2d(tf(num(:).', den(:).'), Ts, 'zoh');
[numd, dend] = tfdata(tfd, 'v');
numd = numd / dend(1); A = dend / dend(1);
first = find(abs(numd) > 1e-12, 1, 'first');
d = first - 2; B = numd(first:end);
end

function m = modelInfo(s)
m.Ts = s.Ts;
m.A = s.A; m.B = s.B; m.C = s.C;
m.Ad = s.Ad; m.Bd = s.Bd;
m.eigA = cplx(eig(s.A)); m.eigAd = cplx(eig(s.Ad));
m.dcgain = dcgain(ss(s.A, s.B, s.C, 0));
m.rank_ctrb = rank(ctrb(s.Ad, s.Bd)); m.rank_obsv = rank(obsv(s.Ad, s.Cd));
m.Aio = s.Aio; m.Bio = s.Bio; m.d = s.d;
m.P = s.P; m.Q = s.Q; m.R = s.R; m.N = [];
m.hp = s.hp; m.lambda = s.lambda;
m.umin = s.umin; m.umax = s.umax; m.ymin = s.ymin; m.ymax = s.ymax;
% DT step response comparison SS route vs I/O route (model validation)
n = 200;
ys = step(ss(s.Ad, s.Bd, s.Cd, 0, s.Ts), (0:n-1)*s.Ts);
yi = step(tf([zeros(1, s.d+1) s.Bio], s.Aio, s.Ts), (0:n-1)*s.Ts);
m.ss_vs_io_maxdiff = max(abs(ys(:) - yi(:)));
end

function c = cplx(v)
c = [real(v(:)) imag(v(:))];
end

function r = refSched(tab, Ts)
r = struct('sampleStep', {}, 'value', {});
for i = 1:size(tab, 1)
    r(i).sampleStep = round(tab(i, 1) / Ts);
    r(i).value = tab(i, 2);
end
end

function w = refHist(r, n)
w = zeros(1, n);
st = [r.sampleStep]; va = [r.value];
for k = 1:n
    idx = find(st <= k - 1, 1, 'last'); if isempty(idx), idx = 1; end
    w(k) = va(idx);
end
end

% =====================================================================
%                     SS-MPC (same algebra as runMPCStudy.m)
% =====================================================================
function [phi, gam, G, F, K] = ssMatrices(Ad, Bd, N, P, Q, R)
nx = size(Ad, 1); nu = size(Bd, 2);
phi = zeros(N*nx, nx); gam = zeros(N*nx, N*nu);
for i = 1:N
    ri = (i-1)*nx + (1:nx);
    phi(ri, :) = Ad^i;
    for j = 1:i
        gam(ri, (j-1)*nu + (1:nu)) = Ad^(i-j) * Bd;
    end
end
om = []; for i = 1:N-1, om = blkdiag(om, Q); end, om = blkdiag(om, P);
ps = []; for i = 1:N, ps = blkdiag(ps, R); end
G = 2*(ps + gam'*om*gam); G = (G + G')/2;
F = 2*gam'*om*phi;
K = -(G \ F);
end

function [Jqp, cvec, W] = ssConstraints(Ad, Bd, Cd, N, phi, gam, umin, umax, ymin, ymax)
m = size(Bd, 2); ny = size(Cd, 1); nx = size(Ad, 1);
M0 = [zeros(m, nx); zeros(m, nx); -Cd; Cd];
E0 = [-eye(m); eye(m); zeros(2*ny, m)];
b0 = [-umin; umax; -ymin; ymax];
rM = size(M0, 1);
Delta = [M0; zeros(N*rM, nx)];
Ups = []; for k = 2:N+1, Ups = blkdiag(Ups, M0); end
Ups = [zeros(rM, nx*N); Ups];
Eps = []; for k = 1:N, Eps = blkdiag(Eps, E0); end
Eps = [Eps; zeros(rM, m*N)];
cvec = repmat(b0, N+1, 1);
Jqp = Ups*gam + Eps;
W = -Delta - Ups*phi;
end

function res = simSS(s, N, x0, ref, simT, constrained, plant, dist)
if nargin < 7 || isempty(plant), plant = struct('Ad', s.Ad, 'Bd', s.Bd, 'Cd', s.Cd); end
if nargin < 8, dist = []; end
[phi, gam, G, F, K] = ssMatrices(s.Ad, s.Bd, N, s.P, s.Q, s.R);
[xInf, uInf] = solveReferenceSchedule(s.Ad, s.Bd, s.Cd, ref);
if constrained
    [Jqp, cvec, W] = ssConstraints(s.Ad, s.Bd, s.Cd, N, phi, gam, s.umin, s.umax, s.ymin, s.ymax);
    opts = optimoptions('quadprog', 'Display', 'off');
end
n = round(simT / s.Ts);
nx = size(s.Ad, 1);
X = zeros(nx, n+1); X(:, 1) = x0(:);
U = zeros(1, n); Y = zeros(1, n+1); Y(1) = plant.Cd*X(:, 1);
st = [ref.sampleStep];
tc = zeros(1, n); fails = 0; active = 0;
for k = 1:n
    idx = find(st <= k-1, 1, 'last'); if isempty(idx), idx = 1; end
    xi = xInf{idx}; ui = uInf{idx};
    x = X(:, k);
    t0 = tic;
    if ~constrained
        up = ui + K*(x - xi); u = up(1);
    else
        Ui = repmat(ui(:), N, 1);
        [Uo, ~, ef, ~, lam] = quadprog(G, F*x - F*xi - G*Ui, Jqp, cvec + W*x, [], [], [], [], [], opts);
        if ef <= 0 || isempty(Uo), fails = fails + 1; Uo = zeros(N, 1); end
        if ~isempty(lam) && any(lam.ineqlin > 1e-6), active = active + 1; end
        u = Uo(1);
    end
    tc(k) = toc(t0);
    U(k) = u;
    ud = u; if ~isempty(dist) && (k-1)*s.Ts >= dist.t, ud = u + dist.val; end
    X(:, k+1) = plant.Ad*x + plant.Bd*ud;
    Y(k+1) = plant.Cd*X(:, k+1);
end
w = refHist(ref, n+1);
res = pack(s, Y, [U U(end)], w, X, tc, ref);
res.N = N; res.constrained = constrained;
res.K1 = K(1, :);
res.cl_eig = cplx(eig(s.Ad + s.Bd*K(1, :)));
res.cl_rho = max(abs(eig(s.Ad + s.Bd*K(1, :))));
res.uInf = cellfun(@(v) v, uInf)'; res.xInf = [xInf{:}];
res.qp_fail = fails; res.qp_active_steps = active;
end

% =====================================================================
%                I/O-MPC / GPC (same algebra as runMPCStudyIO.m)
% =====================================================================
function res = simIO(s, hp, lambda, ref, simT, plant, dist, sat)
if nargin < 6, plant = []; end
if nargin < 7, dist = []; end
if nargin < 8, sat = []; end
A = s.Aio; B = s.Bio; d = s.d;
hi = d + 1; hc = hp - d;
dio = solveDiophantineIO(A, B, s.Cpol, s.Dpol, d, hi, hp, hc);
[R, S, T, gam] = computeRST_IO(dio, s.Cpol, d, hi, hp, hc, lambda);
RD = conv(R, s.Dpol);
n = round(simT / s.Ts);
w = refHist(ref, n+1);
U = zeros(1, n+1); Y = zeros(1, n+1);
nx = size(s.Ad, 1); x = zeros(nx, 1);
if isempty(plant), plant = struct('Ad', s.Ad, 'Bd', s.Bd, 'Cd', s.Cd); end
X = zeros(nx, n+1);
tc = zeros(1, n+1);
for k = 1:n+1
    % plant (state-space realisation of the same physical model, zero IC)
    Y(k) = plant.Cd*x; X(:, k) = x;
    t0 = tic;
    u = 0;
    for i = 1:numel(RD)-1, u = u - RD(i+1)*pst(U, k-i); end
    for i = 0:numel(S)-1,  u = u - S(i+1)*pst(Y, k-i); end
    for i = 0:numel(T)-1,  u = u + T(i+1)*pst(w, k-i); end
    U(k) = u / RD(1);
    if ~isempty(sat), U(k) = min(max(U(k), sat(1)), sat(2)); end
    tc(k) = toc(t0);
    ud = U(k); if ~isempty(dist) && (k-1)*s.Ts >= dist.t, ud = ud + dist.val; end
    x = plant.Ad*x + plant.Bd*ud;
end
res = pack(s, Y, U, w, X, tc, ref);
res.hp = hp; res.lambda = lambda; res.hi = hi; res.hc = hc; res.d = d;
res.R = R; res.S = S; res.T = T; res.gamma = gam;
res.S1 = sum(S); res.T1 = sum(T);
% closed-loop characteristic polynomial  A*D*R + z^-(d+1) B S
P = addp(conv(conv(A, s.Dpol), R), [zeros(1, d+1) conv(B, S)]);
rts = roots(P);
res.cl_eig = cplx(rts); res.cl_rho = max(abs(rts));
end

function v = pst(x, k)
if k >= 1, v = x(k); else, v = 0; end
end

function c = addp(a, b)
n = max(numel(a), numel(b));
c = [a zeros(1, n-numel(a))] + [b zeros(1, n-numel(b))];
end

% =====================================================================
%                               METRICS
% =====================================================================
function res = pack(s, Y, U, w, X, tc, ref)
Ts = s.Ts; n = numel(Y);
t = (0:n-1)*Ts;
res.t = t; res.y = Y; res.u = U; res.w = w; res.x = X;
res.umax_abs = max(abs(U));
du = diff(U); res.dumax_abs = max(abs(du));
res.u_viol = sum(U > s.umax + 1e-6 | U < s.umin - 1e-6);
res.y_viol = sum(Y > s.ymax + 1e-6 | Y < s.ymin - 1e-6);
res.energy = sum(U.^2) * Ts;
res.IAE = sum(abs(w - Y)) * Ts;
res.ISE = sum((w - Y).^2) * Ts;
res.tc_mean_us = mean(tc) * 1e6; res.tc_max_us = max(tc) * 1e6;
% step metrics per reference segment
st = [[ref.sampleStep] n-1];
seg = struct('y0', {}, 'r', {}, 'os', {}, 'tr', {}, 'ts', {}, 'ess', {});
for i = 1:numel(ref)
    a = st(i) + 1; b = st(i+1);
    if b <= a, continue; end
    yy = Y(a:b); r = ref(i).value; y0 = Y(a); tt = (0:numel(yy)-1)*Ts;
    seg(end+1) = stepMetrics(tt, yy, y0, r); %#ok<AGROW>
end
res.seg = seg;
end

function m = stepMetrics(t, y, y0, r)
m.y0 = y0; m.r = r;
dy = r - y0;
m.ess = r - y(end);
if abs(dy) < 1e-9
    band = max(0.02*max(abs(y - r)), 1e-9);
    m.os = NaN; m.tr = NaN;
else
    yn = (y - y0) / dy;
    m.os = max(0, (max(yn) - 1) * 100);
    i10 = find(yn >= 0.1, 1); i90 = find(yn >= 0.9, 1);
    if isempty(i10) || isempty(i90), m.tr = NaN; else, m.tr = t(i90) - t(i10); end
    band = 0.02*abs(dy);
end
out = find(abs(y - r) > band, 1, 'last');
if isempty(out), m.ts = 0; elseif out == numel(y), m.ts = NaN; else, m.ts = t(out + 1); end
end

% =====================================================================
%                               SWEEPS
% =====================================================================
function sw = sweepSS_N(s, Ns, ref, simT, x0)
if nargin < 5, x0 = zeros(size(s.Ad, 1), 1); end
sw = struct('N', {}, 'rho', {}, 'ts', {}, 'os', {}, 'umax', {}, 'IAE', {}, 'K1', {}, 'y', {}, 'u', {});
for N = Ns
    r = simSS(s, N, x0, ref, simT, false);
    sw(end+1) = struct('N', N, 'rho', r.cl_rho, 'ts', r.seg(1).ts, 'os', r.seg(1).os, ...
        'umax', r.umax_abs, 'IAE', r.IAE, 'K1', r.K1, 'y', r.y, 'u', r.u); %#ok<AGROW>
end
end

function sw = sweepSS_R(s, N, Rs, ref, simT)
sw = struct('R', {}, 'rho', {}, 'ts', {}, 'os', {}, 'umax', {}, 'IAE', {}, 'energy', {}, 'y', {}, 'u', {});
for Rv = Rs
    s2 = s; s2.R = Rv;
    r = simSS(s2, N, zeros(size(s.Ad, 1), 1), ref, simT, false);
    sw(end+1) = struct('R', Rv, 'rho', r.cl_rho, 'ts', r.seg(1).ts, 'os', r.seg(1).os, ...
        'umax', r.umax_abs, 'IAE', r.IAE, 'energy', r.energy, 'y', r.y, 'u', r.u); %#ok<AGROW>
end
end

function sw = sweepIO_lambda(s, hp, Ls, ref, simT)
sw = struct('lambda', {}, 'rho', {}, 'ts', {}, 'os', {}, 'umax', {}, 'IAE', {}, 'energy', {}, 'y', {}, 'u', {});
for L = Ls
    r = simIO(s, hp, L, ref, simT);
    sw(end+1) = struct('lambda', L, 'rho', r.cl_rho, 'ts', r.seg(1).ts, 'os', r.seg(1).os, ...
        'umax', r.umax_abs, 'IAE', r.IAE, 'energy', r.energy, 'y', r.y, 'u', r.u); %#ok<AGROW>
end
end

function sw = sweepIO_hp(s, hps, L, ref, simT)
sw = struct('hp', {}, 'rho', {}, 'ts', {}, 'os', {}, 'umax', {}, 'IAE', {}, 'y', {}, 'u', {});
for hp = hps
    r = simIO(s, hp, L, ref, simT);
    sw(end+1) = struct('hp', hp, 'rho', r.cl_rho, 'ts', r.seg(1).ts, 'os', r.seg(1).os, ...
        'umax', r.umax_abs, 'IAE', r.IAE, 'y', r.y, 'u', r.u); %#ok<AGROW>
end
end
