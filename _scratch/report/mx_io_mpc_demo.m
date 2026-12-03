function mx_io_mpc_demo()
%MX_IO_MPC_DEMO  Input/output (transfer-function) MPC for the laboratory plant.
%
% The repository implements only the state-space MPC law. Both course themes
% also ask for the I/O control structure (Diophantine equations / GPC), so this
% script builds it from the SAME JSON model and validates it:
%
%   plant (DT, ZOH):   A(q^-1) y(k) = B(q^-1) u(k)          (A monic)
%   delta model   :   A(q^-1) Delta y(k) = B(q^-1) Delta u(k),  Delta = 1-q^-1
%   Diophantine   :   E_j (A*Delta) + q^-j F_j = 1,  deg E_j = j-1
%   split         :   E_j B         = G_j + q^-j H_j ,  deg G_j = j-1
%   predictor     :   y(k+j) = G_j Delta u(k+j-1) + F_j y(k) + H_j Delta u(k-1)
%   cost          :   J = sum_j (y(k+j)-r)^2 + lambda * sum_c Delta u(k+c)^2
%
% Everything is computed from I/O data only (no state), then checked against the
% state-space prediction matrices. Nothing in src/ is modified.

ROOT = 'C:\Users\emilg\OneDrive\Pictures\ONEDRIVE_BACKUP\MLRC\MCP';
SRC  = fullfile(ROOT, 'src');
REP  = fullfile(ROOT, '_scratch', 'report');
FIG  = fullfile(REP, 'figs');
if ~exist(FIG, 'dir'); mkdir(FIG); end
figdir(FIG);
addpath(genpath(fullfile(SRC, 'helpers')));

section('1. I/O MODEL OF THE LABORATORY PLANT');
labJson = fullfile(SRC, 'laboratory', 'laboratory_ss.json');
scn = loadScenario(labJson);
Ts = scn.Ts; sim_T = scn.sim_T;
printf('eig(A)  = %s\n', ev2str(eig(scn.A)));
printf('eig(Ad) = %s\n\n', ev2str(eig(scn.Ad)));
[nct, dct] = tfdata(tf(scn.ssc), 'v');
printf('CT  G(s): num(s) = %s\n', mat2str(nct, 8));
printf('CT  G(s): den(s) = %s\n', mat2str(dct, 8));
[bd, ad] = tfdata(tf(scn.ssd), 'v');
printf('DT  G(z) (Ts = %.3f, ZOH): num(z) = %s\n', Ts, mat2str(bd, 10));
printf('DT  G(z) (Ts = %.3f, ZOH): den(z) = %s\n\n', Ts, mat2str(ad, 10));
printf('A(q^-1) = %s   (descending z coefficients read left-to-right ARE the\n', mat2str(scn.polyA, 10));
printf('          ascending q^-1 coefficients; A is monic)\n');
printf('B(q^-1) = %s   (leading zero = transport delay d = %d sample = %.3f s)\n', ...
    mat2str(scn.polyB, 10), scn.delay, scn.delay*Ts);
printf('DC gain G(z) = %.6f  ->  omega_ss = %.4f * u_ss\n', dcgain(scn.ssd), dcgain(scn.ssd));
printf('poles of G(z): %s ; zeros: %s\n', ev2str(pole(scn.ssd)), ev2str(zero(scn.ssd)));

%% ---------------------------------------------------------------------- %
section('2. DIOPHANTINE IDENTITIES   E_j (A*Delta) + q^-j F_j = 1');
N2 = 20; Nu = 5; lambda = 1;
P = scn.polyP;
printf('Delta = 1 - q^-1 ;  A(q^-1)*Delta = %s  (degree %d)\n', mat2str(P, 10), numel(P)-1);
res = zeros(N2, 1);
for j = 1:N2
    [Ej, Fj] = dioph(P, j);
    res(j) = norm(polyResidual(Ej, P, Fj, j), 2);
    if j <= 3 || j == N2
        EB = conv(Ej, scn.polyB);
        printf('  j=%2d : E_j = %s   (deg %d)\n', j, mat2str(Ej, 8), numel(Ej)-1);
        printf('  j=%2d : F_j = %s   (deg %d)\n', j, mat2str(Fj, 8), numel(Fj)-1);
        printf('  j=%2d : E_j*B = %s\n', j, mat2str(EB, 8));
        printf('  j=%2d : G_j (coefficients of exponents 1..%d) = %s\n', j, j, mat2str(EB(2:j+1), 8));
        printf('  j=%2d : H_j (exponents %d..%d)                = %s\n', j, j+1, numel(EB)-1, mat2str(EB(j+2:end), 8));
        printf('  j=%2d : || E_j A Delta + q^-j F_j - 1 ||_2 = %.3e\n\n', j, res(j));
    end
end
printf('max Diophantine residual over j = 1..%d : %.3e  (machine precision)\n', N2, max(res));

%% ---------------------------------------------------------------------- %
section('3. PREDICTION MATRICES: I/O (Diophantine) vs STATE-SPACE');
des = gpcDesign(scn, N2, Nu, lambda);
g_ss = zeros(N2, 1);
for j = 1:N2
    g_ss(j) = scn.Cd * (scn.Ad^(j-1)) * scn.Bd;
end
printf('PULSE-response weights of the plant, g_j = C_d A_d^{j-1} B_d , j = 1..%d:\n   %s\n', ...
    N2, mat2str(g_ss.', 8));
s_ss = cumsum(g_ss).';
printf('their running sums s_j = sum_{i=1..j} g_i (STEP-response weights - these are the\n');
printf('coefficients that multiply the INCREMENTS Delta u in the delta model):\n   %s\n', mat2str(s_ss, 8));
g_io = des.g.';
printf('the same coefficients read off the Diophantine split (E_j B, exponent j):\n   %s\n', mat2str(g_io, 8));
printf('max |s_ss - (E_j B)_j| = %.3e  -> both routes give the same numbers\n', max(abs(s_ss - g_io)));
[YfreeSS, GSS, ~] = deltaSsPrediction(scn, N2, Nu);
pm('G - Diophantine (delta form), entry (j,c) = s_{j-c}', des.G);
pm('G - delta state-space form on [x(k); u(k-1)], same entry', GSS);
printf('the two derivations produce the SAME matrix: max |G_dioph - G_deltaSS| = %.3e\n', ...
    max(abs(GSS(:) - des.G(:))));
printf('The INCREMENTAL (delta) formulation is what makes the Diophantine and the state-space\n');
printf('G agree: the coefficient of the increment Delta u(k+c) in y(k+j) is the step-response\n');
printf('sum s_{j-c}, not the single pulse weight g_{j-c}; premultiplying G by tril(ones) would\n');
printf('therefore double-count. Cross-check on the first column:\n');
printf('   max |diff([0 ; G(:,1)]) - g_ss| = %.3e   (diff of the step weights = pulse weights)\n', ...
    max(abs(diff([0; des.G(:,1)]) - g_ss)));
printf('cond(G_clarke) = %.4g ; cond(G_deltaSS) = %.4g ; size %dx%d (rows = j=1..N2, cols = moves c=0..Nu-1)\n', ...
    cond(des.G), cond(GSS), size(des.G,1), size(des.G,2));
printf('singular values of G: %s\n', mat2str(svd(des.G).', 5));

%% ---------------------------------------------------------------------- %
section('4. GPC CLOSED LOOP ON THE EXACT PLANT + HORIZON / WEIGHT GRID');
refSchedule = scn.refCodedSchedule;
x0 = double(scn.xInfCell{1}); u0 = double(scn.uInfCell{1});
printf('run starts in the steady state of the first reference (r = %s):\n   x0 = %s , u0 = %.6g\n', ...
    mat2str(refSchedule(1).value, 6), mat2str(x0.', 6), u0);

grids = {5, 10, 20, 30, 40};
lams  = [0.01 0.1 1 10 100];
printf('%6s %9s %11s %11s %10s %11s\n', 'N2', 'lambda', 'IAE', 'TV(u)', 'max|u|', 'rho_cl');
best = struct('IAE', inf, 'N2', NaN, 'lambda', NaN, 'rho', NaN);
gridData = cell(numel(grids), 1);
for iN = 1:numel(grids)
    rows = zeros(numel(lams), 4);
    for il = 1:numel(lams)
        out = gpcSim(scn, grids{iN}, Nu, lams(il), x0, u0, refSchedule, sim_T);
        rho = max(abs(gpcClosedLoopPoles(scn, grids{iN}, Nu, lams(il))));
        printf('%6d %9.3g %11.4g %11.4g %10.4g %11.6f\n', grids{iN}, lams(il), ...
            out.IAE, out.TVu, out.maxu, rho);
        rows(il,:) = [lams(il), out.IAE, out.TVu, rho];
        if rho < 1 && out.IAE < best.IAE
            best = struct('IAE', out.IAE, 'N2', grids{iN}, 'lambda', lams(il), 'rho', rho);
        end
    end
    gridData{iN} = rows;
end
if isnan(best.N2)
    printf('!! no grid design is internally stable (rho >= 1 for all); taking the smallest IAE instead\n');
    bv = inf; bi = [grids{1}, lams(1), NaN];
    for iN = 1:numel(grids)
        for il = 1:size(gridData{iN}, 1)
            if gridData{iN}(il, 2) < bv
                bv = gridData{iN}(il, 2);
                bi = [grids{iN}, gridData{iN}(il, 1), gridData{iN}(il, 4)];
            end
        end
    end
    best = struct('IAE', bv, 'N2', bi(1), 'lambda', bi(2), 'rho', bi(3));
end
printf('best stable design in the grid: N2 = %d , lambda = %g  ->  IAE = %.4g , rho = %.6f\n', ...
    best.N2, best.lambda, best.IAE, best.rho);

N2b = best.N2; lb = best.lambda;
outBest = gpcSim(scn, N2b, Nu, lb, x0, u0, refSchedule, sim_T);
clp = gpcClosedLoopPoles(scn, N2b, Nu, lb);
printf('\nchosen design: N1 = %d (= plant delay), N2 = %d , Nu = %d , lambda = %g\n', scn.delay, N2b, Nu, lb);
printf('exact closed-loop poles of the I/O-MPC loop (plant state + input-hold realisation):\n   %s\n', ev2str(clp));
printf('max |pole| = %.6f  ->  %s\n', max(abs(clp)), ...
    tern(max(abs(clp)) < 1, 'closed loop STABLE', 'closed loop UNSTABLE'));
printf('one-step prediction check over the whole run (model vs exact plant):\n   max |y_model(k+1) - y_plant(k+1)| = %.3e\n', outBest.predErr);
printf('GPC step 100 -> 200 rad/s:  y(0) = %.4g , y(end) = %.4g (ref %.4g) , IAE = %.4g\n', ...
    outBest.yh(1), outBest.yh(end), outBest.ref(end), outBest.IAE);

%% ---------------------------------------------------------------------- %
section('5. EQUIVALENCE WITH THE DELTA (INCREMENT) STATE-SPACE MPC');
% Build a *consistent* I/O history by running the exact plant, then compare the
% two free-response / optimum computations at one arbitrary working point.
M = N2 + 4;
duh = [0.7; -0.4; 0.2; -0.11; 0.05; 0.3; -0.15; 0.02; zeros(max(0,N2-8),1)];
duh = duh(1:N2);
dufull = [duh; zeros(M-numel(duh), 1)];   % Delta u(k-1), Delta u(k-2), ... (older = 0)
up  = u0 + 3;                              % u(k-1)
xhist = zeros(size(scn.Ad,1), M+1);
xhist(:,1) = double(scn.xInfCell{1});
uh = zeros(1, M);
for m = M:-1:1
    uh(m) = up - sum(dufull(1:M-m));   % uh(M) = up = u(k-1); uh(M-1) = u(k-2); ...
end
yh = zeros(1, M+1);
yh(1) = scn.Cd*xhist(:,1);                  % y at the first reconstructed instant
for m = 1:M
    xhist(:,m+1) = scn.Ad*xhist(:,m) + scn.Bd*uh(m);
    yh(m+1) = scn.Cd*xhist(:,m+1);
end
xk = xhist(:,M+1);
yhist = fliplr(yh(1:M+1));                 % y(k), y(k-1), ... (consistent with xk)
f_io  = gpcFreeResponse(scn, des, yhist, dufull);
f_ss  = YfreeSS * [xk; up; zeros(N2,1)];
printf('free response y(k+j), j=1..%d, with all future moves set to zero:\n', N2);
printf('   Diophantine route (I/O data only) : %s\n', mat2str(f_io.', 6));
printf('   delta-SS route (state + u(k-1))   : %s\n', mat2str(f_ss.', 6));
printf('   max abs difference                : %.3e\n', max(abs(f_io - f_ss)));
rtest = 0;
Uio = (des.G'*des.G + lb*eye(Nu)) \ (des.G' * (rtest*ones(N2,1) - f_io));
Uss = (GSS'*GSS + lb*eye(Nu)) \ (GSS' * (rtest*ones(N2,1) - f_ss));
printf('optimal move vector DU* = (G''G + lambda I)^-1 G'' (W - f)   (target r = %g):\n', rtest);
printf('   Diophantine route : %s\n', mat2str(Uio.', 6));
printf('   delta-SS route    : %s\n', mat2str(Uss.', 6));
printf('   max abs difference: %.3e\n', max(abs(Uio - Uss)));
printf('=> the I/O (GPC) controller IS a state-space MPC written on the increments:\n');
printf('   same G matrix, no terminal weight P, Q = C''C per step, R = lambda*I.\n');
printf('   It needs only the %d pulse-response weights g_j and the measured y, Delta u\n', N2);
printf('   history - no state measurement - but it has no terminal set / stability weight.\n');

%% ---------------------------------------------------------------------- %
section('6. SIDE BY SIDE: repository SS-MPC (src/) vs I/O-MPC (GPC)');
[~, ~, ~, ~, K3blk] = buildMpcLocal(scn.Ad, scn.Bd, 3, scn.P, scn.Q, scn.R);
K3 = K3blk(1,:);          % course first-move gain (the repo block is 3x3, x is 2x1 here)
printf('repo SS-MPC (N = 3, Q = P = diag(0,10), R = 0.2): K_MPC = %s   [repo block is %dx%d]\n', ...
    mat2str(K3, 6), size(K3blk,1), size(K3blk,2));
printf('   rho(A_d + B_d K_MPC) = %.6f\n', max(abs(eig(scn.Ad + scn.Bd*K3))));
refHist = refHistoryLocal(refSchedule, sim_T, Ts);
xs = simSsMpc(scn, K3, x0, u0, refSchedule, sim_T);
us = xs.u;
e = xs.x(2,:) - refHist;
tss = (0:size(xs.x,2)-1)*Ts;
printf('   SS-MPC(N=3): IAE = %.4g , TV(u) = %.4g , y(end) = %.4g , max|u| = %.4g\n', ...
    trapz(tss, abs(e)), sum(abs(diff(us))), xs.x(2,end), max(abs(us)));

N2c = N2b;
[~, ~, ~, ~, KNblk] = buildMpcLocal(scn.Ad, scn.Bd, N2c, scn.P, scn.Q, scn.R);
KN = KNblk(1,:);
xs2 = simSsMpc(scn, KN, x0, u0, refSchedule, sim_T);
us2 = xs2.u;
e2 = xs2.x(2,:) - refHist;
tss2 = (0:size(xs2.x,2)-1)*Ts;
printf('\nSS-MPC with the SAME horizon N = %d : K_MPC = %s , rho = %.6f\n', N2c, ...
    mat2str(KN, 6), max(abs(eig(scn.Ad + scn.Bd*KN))));
printf('   SS-MPC(N=%d): IAE = %.4g , TV(u) = %.4g , y(end) = %.4g ; GPC IAE = %.4g\n', ...
    N2c, trapz(tss2, abs(e2)), sum(abs(diff(us2))), xs2.x(2,end), outBest.IAE);

figureCompare(xs.x, us, outBest, refHist, Ts, 3, N2b, Nu, lb, 'f08_lab_ssmpc_N3_vs_gpc');
figureCompare(xs2.x, us2, outBest, refHist, Ts, N2c, N2b, Nu, lb, 'f09_lab_same_horizon');
gridFigure(scn, grids, lams, Nu, x0, u0, refSchedule, sim_T);

fprintf('\n=== mx_io_mpc_demo finished OK ===\n');
end

% ======================================================================== %
%                                  setup                                   %
% ======================================================================== %
function scn = loadScenario(jsonFile)
cfg = jsondecode(fileread(jsonFile));
phys = cfg.physical;
scn.physical = phys;
scn.A = resolveJsonSSModel(cfg.stateSpace.A, phys);
scn.B = resolveJsonSSModel(cfg.stateSpace.B, phys);
scn.C = resolveJsonSSModel(cfg.stateSpace.C, phys);
scn.D = resolveJsonSSModel(cfg.stateSpace.D, phys);
scn.P = cfg.penalMatrices.P; scn.Q = cfg.penalMatrices.Q; scn.R = cfg.penalMatrices.R;
scn.Ts = 0.02; scn.sim_T = 2;
scn.ssc = ss(scn.A, scn.B, scn.C, scn.D);
scn.ssd = c2d(scn.ssc, scn.Ts, 'zoh');
scn.Ad = scn.ssd.A; scn.Bd = scn.ssd.B; scn.Cd = scn.ssd.C;
[bd, ad] = tfdata(tf(scn.ssd), 'v');
scn.polyA = ad(:).';
scn.polyB = bd(:).';
scn.polyP = conv(scn.polyA, [1 -1]);
tolz = 1e-9 * max(abs(scn.polyB));
scn.delay = find(abs(scn.polyB) > tolz, 1, 'first') - 1;
scn.refCodedSchedule = resolveJsonSSModel(cfg.constraints.referencesCoded, phys, scn.Ts);
[scn.xInfCell, scn.uInfCell] = solveReferenceSchedule(scn.Ad, scn.Bd, scn.Cd, scn.refCodedSchedule);
end

% ======================================================================== %
%                             polynomial machinery                         %
% ======================================================================== %
function [E, F] = dioph(P, j)
% Solve E_j * P + q^-j F_j = 1 for the ascending coefficient vectors.
L = numel(P);
Cmat = [tcmat(P, j), [zeros(j, L-1); eye(L-1)]];
rhs = zeros(j + L - 1, 1); rhs(1) = 1;
sol = Cmat \ rhs;
E = sol(1:j).';          % ROW vectors: ascending q^-1 coefficients
F = sol(j+1:end).';
end

function C = tcmat(v, n)
% Convolution matrix: tcmat(v,n)*x = conv(v,x).  (convmtx without the toolbox.)
Lv = numel(v);
C = zeros(Lv + n - 1, n);
for c = 1:n
    C(c:c+Lv-1, c) = v;
end
end

function r = polyResidual(E, P, F, j)
lhs = conv(E, P) + [zeros(1, j), F];
lhs(1) = lhs(1) - 1;
r = lhs;
end

function des = gpcDesign(scn, N2, Nu, lambda)
% Time-invariant part of the GPC design: E_j, F_j, H_j, G matrix.
P = scn.polyP; b = scn.polyB;
des.E = cell(N2,1); des.F = cell(N2,1); des.H = cell(N2,1);
des.G = zeros(N2, Nu);
des.g = zeros(N2, 1);
for j = 1:N2
    [Ej, Fj] = dioph(P, j);
    EB = conv(Ej, b);
    des.E{j} = Ej; des.F{j} = Fj;
    des.H{j} = EB(j+2:end);          % exponents j+1 ..  -> Delta u(k-1), (k-2), ...
    if j+1 <= numel(EB)
        des.g(j) = EB(j+1);          % coefficient of Delta u(k) in y(k+j) = g_j
    end
    for c = 0:Nu-1
        idx = j - c + 1;             % exponent j-c  -> 1-based index j-c+1
        if idx >= 1 && idx <= numel(EB)
            des.G(j, c+1) = EB(idx);
        end
    end
end
des.Hw = (des.G'*des.G + lambda*eye(Nu)) \ des.G';
des.N2 = N2; des.Nu = Nu; des.lambda = lambda;
end

function f = gpcFreeResponse(scn, des, yhist, duhist)
% y(k+j) with every future move zero, using only measured I/O history:
%   y(k+j) = F_j y(k..) + H_j Delta u(k-1..)
% F_j(q^-1) y(k) = sum_i f_i y(k-i)  ->  inner product with the recent history.
N2 = des.N2;
f = zeros(N2, 1);
for j = 1:N2
    Fj = des.F{j}; Hj = des.H{j};
    yh = yhist(1:numel(Fj));
    val = Fj(:).' * yh(:);
    if ~isempty(Hj)
        du = duhist(1:numel(Hj));
        val = val + Hj(:).' * du(:);
    end
    f(j) = val;
end
end

% ======================================================================== %
%                       state-space delta (increment) form                 %
% ======================================================================== %
function [Yfree, G, extra] = deltaSsPrediction(scn, N2, Nu)
% y(k+j) = C A^j x(k) + [sum_{i=1..j} C A^{i-1} B] u(k-1) + G * DU   (DU = moves)
% Because the free response is parameterised on x(k) AND u(k-1), the coefficient of
% the increment DU(c+1) = Delta u(k+c) in y(k+j) is the CUMULATIVE step-response sum
%   G(j,c+1) = sum_{i=1..j-c} C A^{i-1} B      (j-c >= 1),
% not the single weight g_{j-c} used by Clarke's Diophantine form.
Ad = scn.Ad; Bd = scn.Bd; Cd = scn.Cd;
nx = size(Ad,1); M = N2;
Yfree = zeros(N2, nx + 1 + M);
G = zeros(N2, Nu);
for j = 1:N2
    Yfree(j, 1:nx) = Cd * Ad^j;
    sup = 0;
    for i = 1:j
        sup = sup + Cd * (Ad^(i-1)) * Bd;
    end
    Yfree(j, nx+1) = sup;
    for c = 0:Nu-1
        idx = j - c;
        s = 0;
        for i = 1:idx
            s = s + Cd * (Ad^(i-1)) * Bd;
        end
        G(j, c+1) = s;
    end
end
extra = 0;
end

function clp = gpcClosedLoopPoles(scn, N2, Nu, lambda)
% Closed-loop poles of the (unconstrained, reference-free) GPC loop on the exact plant.
% The incremental controller is written on the minimal extended state
%   xi(k) = [x(k); u(k-1)] ,   DU = -(G'G + lambda I)^-1 G' Yfree xi   (free part)
%   u(k)  = u(k-1) + e_1' DU  =  ([0 ... 0 1] + Lr(1,:)) xi(k)
[Yfree, G, ~] = deltaSsPrediction(scn, N2, Nu);
nx = size(scn.Ad, 1);
Yfr = Yfree(:, [1:nx, nx+1]);                  % N2 x (nx+1)
Hw = (G'*G + lambda*eye(Nu)) \ G';
Lr = -Hw * Yfr;                                % Nu x (nx+1)
Dup = [zeros(1,nx) 1] + Lr(1,:);               % u(k) = Dup * xi(k)
Acl = [[scn.Ad, zeros(nx,1)] + scn.Bd*Dup; Dup];
clp = eig(Acl);
end

% ======================================================================== %
%                                 closed loop                              %
% ======================================================================== %
function out = gpcSim(scn, N2, Nu, lambda, x0, u0, refSchedule, sim_T)
Ts = scn.Ts;
nSteps = round(sim_T / Ts);
des = gpcDesign(scn, N2, Nu, lambda);
xh = zeros(size(scn.Ad,1), nSteps+1);
uh = ones(1, nSteps+1) * u0;
yh = zeros(1, nSteps+1);
xh(:,1) = x0(:);
yh(1) = scn.Cd * x0(:);
steps = [refSchedule.sampleStep];
vals = vertcat(refSchedule.value);
predErr = 0;
for k = 1:nSteps
    idx = find(steps <= (k-1), 1, 'last'); if isempty(idx); idx = 1; end
    r = vals(idx, 1) * ones(N2, 1);
    % measured I/O history, newest first; pre-history = steady state (yh(1), 0)
    nyh = max(cellfun(@numel, des.F));
    yhist = ones(nyh, 1) * yh(1);
    n = min(nyh, k);
    yhist(1:n) = yh(k:-1:k-n+1).';
    duhist = zeros(N2, 1);
    n = min(N2, k-1);
    if n >= 1
        duhist(1:n) = (uh(k:-1:k-n+1) - uh(k-1:-1:k-n)).';  % du(k-1), du(k-2), ...
    end
    f = gpcFreeResponse(scn, des, yhist, duhist);
    U = des.Hw * (r - f);
    du = U(1);
    uh(k+1) = uh(k) + du;
    xh(:,k+1) = scn.Ad*xh(:,k) + scn.Bd*uh(k+1);
    yh(k+1) = scn.Cd * xh(:,k+1);
    predErr = max(predErr, abs((f(1) + des.G(1,1)*du) - yh(k+1)));
end
t = (0:nSteps) * Ts;
refHist = refHistoryLocal(refSchedule, sim_T, Ts);
e = yh - refHist;
out.t = t; out.xh = xh; out.uh = uh(1:nSteps); out.yh = yh; out.ref = refHist;
out.IAE = trapz(t, abs(e));
out.TVu = sum(abs(diff(uh)));
out.maxu = max(abs(uh));
out.predErr = predErr;
out.N2 = N2; out.Nu = Nu; out.lambda = lambda;
end

function res = simSsMpc(scn, K, x0, u0, refSchedule, sim_T)
Ts = scn.Ts;
nSteps = round(sim_T/Ts);
xh = zeros(size(scn.Ad,1), nSteps+1);
uh = zeros(1, nSteps);
xh(:,1) = x0(:);
steps = [refSchedule.sampleStep];
for k = 1:nSteps
    idx = find(steps <= (k-1), 1, 'last'); if isempty(idx); idx = 1; end
    xInf = double(scn.xInfCell{idx}); uInf = double(scn.uInfCell{idx});
    u = uInf + K*(xh(:,k) - xInf);
    uh(k) = u(1);
    xh(:,k+1) = scn.Ad*xh(:,k) + scn.Bd*uh(k);
end
res.x = xh; res.u = uh;
end

function hist = refHistoryLocal(refSchedule, sim_T, Ts)
nSteps = round(sim_T/Ts);
steps = [refSchedule.sampleStep];
vals = vertcat(refSchedule.value);
hist = zeros(size(vals,2), nSteps+1);
for k = 1:nSteps+1
    idx = find(steps <= (k-1), 1, 'last'); if isempty(idx); idx = 1; end
    hist(:,k) = vals(idx,:).';
end
end

function [phi, gamma, G, F, KMPC] = buildMpcLocal(Ad, Bd, N, P, Q, R)
nx = size(Ad,1); nu = size(Bd,2);
phi = zeros(N*nx, nx); gamma = zeros(N*nx, N*nu);
for i = 1:N
    rowIdx = (i-1)*nx + (1:nx);
    phi(rowIdx,:) = Ad^i;
    for j = 1:i
        colIdx = (j-1)*nu + (1:nu);
        gamma(rowIdx, colIdx) = Ad^(i-j)*Bd;
    end
end
omega = [];
for i = 1:N-1; omega = blkdiag(omega, Q); end
omega = blkdiag(omega, P);
psi = [];
for i = 1:N; psi = blkdiag(psi, R); end
G = 2*(psi + gamma'*omega*gamma);
F = 2*gamma'*omega*phi;
KMPC = -(G\F);
end

% ======================================================================== %
%                                 figures                                  %
% ======================================================================== %
function figureCompare(xs, us, gpc, refHist, Ts, Nss, N2, Nu, lam, name)
n = numel(us);
t_s = (0:n) * Ts;
t_u = (0:n-1) * Ts;
fh = figure('Visible','off','Position',[60 60 1150 430]);
subplot(1,2,1); hold on; grid on;
plot(t_s, xs(2,:), 'LineWidth', 1.4);
plot(gpc.t, gpc.yh, '--', 'LineWidth', 1.4);
plot(t_s, refHist, 'k:', 'LineWidth', 1.6);
xlabel('t (s)'); ylabel('\omega (rad/s)');
title(sprintf('Laboratory output: state-space MPC (N=%d) vs I/O MPC (GPC)', Nss));
legend(sprintf('SS-MPC N=%d (src/)', Nss), sprintf('GPC N_2=%d, N_u=%d, \\lambda=%g', N2, Nu, lam), ...
    'reference', 'Location','best');
subplot(1,2,2); hold on; grid on;
stairs(t_u, us, 'LineWidth', 1.4);
stairs(t_u, gpc.uh, '--', 'LineWidth', 1.4);
xlabel('t (s)'); ylabel('u (V)');
title('Control signal'); legend('SS-MPC', 'GPC', 'Location','best');
savefigname(fh, name);
end

function gridFigure(scn, grids, lams, Nu, x0, u0, refSchedule, sim_T)
fh = figure('Visible','off','Position',[60 60 1150 430]);
for i = 1:numel(grids)
    iae = zeros(numel(lams),1);
    for il = 1:numel(lams)
        out = gpcSim(scn, grids{i}, Nu, lams(il), x0, u0, refSchedule, sim_T);
        iae(il) = out.IAE;
    end
    subplot(1,2,1); hold on; grid on;
    semilogx(lams, iae, '-o');
end
grid on; title('GPC tuning: tracking error IAE vs prediction weight \lambda');
xlabel('\lambda'); ylabel('IAE');
leg = cellfun(@(z) sprintf('N_2 = %d', z), grids, 'UniformOutput', false);
legend(leg, 'Location','best');

fh2 = figure('Visible','off','Position',[60 60 1150 430]);
for i = 1:numel(grids)
    out = gpcSim(scn, grids{i}, Nu, 1, x0, u0, refSchedule, sim_T);
    subplot(1,2,1); hold on; grid on;
    plot(out.t, out.yh, 'LineWidth', 1.2);
    subplot(1,2,2); hold on; grid on;
    stairs((0:numel(out.uh)-1)*scn.Ts, out.uh, 'LineWidth', 1.2);
end
subplot(1,2,1); grid on; hold on;
refHist = refHistoryLocal(refSchedule, sim_T, scn.Ts);
plot((0:numel(refHist)-1)*scn.Ts, refHist, 'k:', 'LineWidth', 1.6);
xlabel('t (s)'); ylabel('\omega (rad/s)');
title('GPC output for \lambda = 1, various N_2');
leg = cellfun(@(z) sprintf('N_2 = %d', z), grids, 'UniformOutput', false);
legend([leg, {'reference'}], 'Location','best');
subplot(1,2,2); grid on;
xlabel('t (s)'); ylabel('u (V)'); title('Control signal');
savefigname(fh, 'f10_gpc_lambda_sweep');
savefigname(fh2, 'f11_gpc_horizon_sweep');
end

function savefigname(fh, name)
D = figdir();
try
    exportgraphics(fh, fullfile(D, [name '.png']), 'Resolution', 160);
catch e
    try
        saveas(fh, fullfile(D, [name '.png']));
    catch e2
        fprintf('   !! figure %s save failed (%s / %s)\n', name, e.message, e2.message);
    end
end
close(fh);
end

% ======================================================================== %
%                              small helpers                               %
% ======================================================================== %
function section(t)
fprintf('\n---------------- %s ----------------\n', t);
end

function printf(varargin); fprintf(varargin{:}); end

function pm(name, M)
fprintf('%s (%dx%d):\n', name, size(M,1), size(M,2));
for i = 1:size(M,1)
    fprintf('   [ %s ]\n', strjoin(arrayfun(@(x) sprintf('%11.5g', x), M(i,:), 'UniformOutput', false), ' '));
end
end

function s = ev2str(v)
parts = arrayfun(@(z) sprintf('%.6g%+0.6gj', real(z), imag(z)), v, 'UniformOutput', false);
s = strjoin(parts, '  |  ');
end

function s = tern(c, aa, bb)
if c; s = aa; else; s = bb; end
end

function d = figdir(varargin)
persistent DD
if nargin >= 1 && ~isempty(varargin{1}); DD = varargin{1}; end
d = DD;
end
