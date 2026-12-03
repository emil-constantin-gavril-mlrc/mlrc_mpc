function mx_report_experiments()
%MX_REPORT_EXPERIMENTS Analysis + verification harness for the MPC report.
% Reads src/ (JSON models + library functions) but NEVER modifies it.
% Produces: _scratch/report/figs/*.png  and text diagnostics on stdout.

ROOT = 'C:\Users\emilg\OneDrive\Pictures\ONEDRIVE_BACKUP\MLRC\MCP';
SRC  = fullfile(ROOT, 'src');
REP  = fullfile(ROOT, '_scratch', 'report');
FIG  = fullfile(REP, 'figs');
if ~exist(FIG, 'dir'); mkdir(FIG); end
figdir(FIG);

addpath(genpath(fullfile(SRC, 'helpers')));

hdr('0. ENVIRONMENT');
fprintf('MATLAB version : %s\n', version);
fprintf('OS             : %s\n', computer);
tbs = {'Control_Toolbox','Optim_Toolbox','Optimization_Toolbox','Signal_Toolbox','Ident_Toolbox','Curvefit_Toolbox','Symbolic_Toolbox','Simulink'};
for i = 1:numel(tbs)
    fprintf('license %-20s : %d\n', tbs{i}, license('test', tbs{i}));
end
try
    op = optimoptions('quadprog');
    fprintf('quadprog default : Algorithm = %s\n', op.Algorithm);
catch e
    fprintf('quadprog unusable: %s\n', e.message);
end
fns = {'quadprog','dlqr','c2d','fminsearch','dlqe','kron','blkdiag'};
for i = 1:numel(fns)
    fprintf('exist(%-12s)   : %d\n', fns{i}, exist(fns{i}, 'file') > 0 || exist(fns{i}) > 0);
end

%% --------------------------------------------------------------------- %
% 1. HOMEWORK_SS worked example (N = 2)
% --------------------------------------------------------------------- %
hdr('1. HOMEWORK_SS (A,B,C,D given, Ts=0.02, N=2, Q=0.1I, P=I, R=2)');
Ah = [-27.47 -0.08; 345.07 -1.11]; Bh = [5.81; 0]; Ch = [0 1]; Dh = 0; Tsh = 0.02;
hwTs = Tsh; hwN = 2; hwQ = 0.1*eye(2); hwP = eye(2); hwR = 2;
ssh  = ss(Ah, Bh, Ch, Dh);
shd  = c2d(ssh, hwTs, 'zoh');
pm('A (CT)  ', Ah); pm('B (CT)  ', Bh);
pm('Ad (ZOH)', shd.A); pm('Bd (ZOH)', shd.B); pm('Cd      ', shd.C);
fprintf('eig(A)  = %s\n', ev2str(eig(Ah)));
fprintf('eig(Ad) = %s\n', ev2str(eig(shd.A)));
[hwphi, hwgamma, hwG, hwF, hwKblk] = buildMpcMatrices(shd.A, shd.B, hwN, hwP, hwQ, hwR);
pm(['Phi (N=' num2str(hwN) ')'], hwphi); pm('Gamma   ', hwgamma);
pm('G       ', hwG); pm('F       ', hwF);
% The course law is K_MPC = -[I_m 0 ... 0] G^-1 F : ONE row (the first move).
hwK = hwKblk(1,:);
fprintf('G is %dx%d  ->  -(G\\F) is %dx%d ; the course gain is its FIRST ROW (1x%d)\n', ...
    size(hwG,1), size(hwG,2), size(hwKblk,1), size(hwKblk,2), size(shd.A,1));
pm('repo  KMPC = -(G\F) (full block)', hwKblk);
fprintf('K_MPC (course, first move)  = [ %.6g  %.6g ]\n', hwK);
fprintf('the repo code is dimensionally valid ONLY because nx = N*nu = %d here;\n', size(shd.A,1));
fprintf('uPred(1) then equals K_MPC*(x-x_inf), i.e. the correct first-move law.\n');
klqr = dlqr(shd.A, shd.B, hwQ, hwR);       % ONE output only: the extra outputs are NOT the Riccati solution
Xlqr = dare(shd.A, shd.B, hwQ, hwR);       % the DARE solution must be requested from dare()
fprintf('K_DLQR  = [ %.6g  %.6g ]   MATLAB convention u = -K x  ->  u_lqr = [ %.6g  %.6g ] x\n', klqr, -klqr);
fprintf('||K_MPC - (-K_DLQR)|| = %.3e   (N=%d short, P=I ~= DARE solution -> real gap)\n', norm(hwK + klqr), hwN);
cl_lqr = shd.A - shd.B*klqr;   % closed loop computed locally: dlqr's 2nd output is NOT this matrix
fprintf('eig(A_d - B_d*K_DLQR) = %s   max|.| = %.6f   (closed loop computed locally)\n', ...
    ev2str(eig(cl_lqr)), max(abs(eig(cl_lqr))));
[~, ~, ~, ~, hwKterm] = buildMpcMatrices(shd.A, shd.B, hwN, Xlqr, hwQ, hwR);
pm('   X (DARE solution)', Xlqr);
fprintf('   with terminal P = X : K_MPC(N=%d) = [ %.6g  %.6g ]  vs  -K_DLQR = [ %.6g  %.6g ]\n', hwN, hwKterm(1,:), -klqr);
fprintf('   ||K_MPC(P=X) - (-K_DLQR)|| = %.3e   <- finite/infinite-horizon equivalence\n', norm(hwKterm(1,:) + klqr));
cl_hwterm = shd.A + shd.B*hwKterm(1,:);
fprintf('   eig(A_d+B_d*K_MPC(P=X)) = %s   max|.| = %.6f  (= LQR closed loop, as the theorem predicts)\n', ...
    ev2str(eig(cl_hwterm)), max(abs(eig(cl_hwterm))));
clhw = shd.A + shd.B*hwK;
fprintf('eig(Ad+Bd*K_MPC) = %s   max|.| = %.6f\n', ev2str(eig(clhw)), max(abs(eig(clhw))));

%% --------------------------------------------------------------------- %
% 2. LABORATORY plant: model resolution + validation (stage 1)
%% --------------------------------------------------------------------- %
hdr('2. LABORATORY (DC motor) - model, discretisation, validation');
labJson = fullfile(SRC, 'laboratory', 'laboratory_ss.json');
lab  = loadScenario(labJson);
pm('A (CT)  ', lab.A); pm('B (CT)  ', lab.B); pm('C       ', lab.C);
fprintf('eig(A)  = %s\n', ev2str(eig(lab.A)));
pm('Ad      ', lab.Ad); pm('Bd      ', lab.Bd); pm('Cd      ', lab.Cd);
fprintf('eig(Ad) = %s\n', ev2str(eig(lab.Ad)));
fprintf('cond(Ad) = %.4g\n', cond(lab.Ad));
rankT = ctrb(lab.Ad, lab.Bd); rankO = obsv(lab.Ad, lab.Cd);
fprintf('rank ctrb(Ad,Bd) = %d / %d ; rank obsv(Ad,Cd) = %d / %d\n', ...
    rank(rankT), size(rankT,1), rank(rankO), size(rankO,1));
structCheck(lab.Ad, lab.Bd, lab.Cd, 'laboratory (JSON as coded)');
ioLab = tf(lab.ssc);
fprintf('I/O model G(s) = C(sI-A)^-1 B  (from ss):\n');
sysout(ioLab);
ioLabD = tf(lab.ssd);
fprintf('I/O model G(z) (Ts=%.3f, ZOH):\n', lab.Ts);
sysout(ioLabD);

fh = figure('Visible','off','Position',[80 80 1000 380]);
tqc = linspace(0, 2, 2001);                      % arbitrary grid is legal for CT models
tqd = 0:lab.Ts:2;                                % DT models need the sample-time grid
[yA, ~] = step(lab.ssc, tqc);  [yB, ~] = step(lab.ssd, tqd);
subplot(1,2,1); hold on; grid on;
plot(tqc, yA, '-', 'LineWidth', 1.4); plot(tqd, yB, '--', 'LineWidth', 1.4);
title('Laboratory plant: step response, CT vs DT (ZOH)');
xlabel('t (s)'); ylabel('\omega (rad/s)'); legend('G(s)','G(z), T_s=0.02','Location','best');
[yC, ~] = step(lab.ssc, tqc);  [yD, ~] = step(ioLab, tqc);
[yE, ~] = step(lab.ssd, tqd);  [yF, ~] = step(ioLabD, tqd);
fprintf('state-space route vs I/O (tf) route, same grid: max|y_ss - y_tf| = CT %.3e , DT %.3e\n', ...
    max(abs(yC - yD)), max(abs(yE - yF)));
subplot(1,2,2); hold on; grid on;
plot(tqc, yD, '-', 'LineWidth', 1.4); plot(tqd, yF, '--', 'LineWidth', 1.4);
title('I/O model (tf from ss) - identical to the state-space response');
xlabel('t (s)'); ylabel('\omega (rad/s)');
legend('G(s) = C(sI-A)^{-1}B','G(z) = C_d(zI-A_d)^{-1}B_d','Location','best');
savefig(fh, 'f01_lab_model_validation');

%% --------------------------------------------------------------------- %
% 3. PROJECT plant: model resolution + A-matrix consistency check
%% --------------------------------------------------------------------- %
hdr('3. PROJECT (vehicle drivetrain) - model + derivation check');
prjJson = fullfile(SRC, 'project', 'project_ss.json');
prj = loadScenario(prjJson);
pm('A (CT, as coded in JSON)', prj.A); pm('B (CT)', prj.B); pm('C', prj.C);
fprintf('eig(A_coded)  = %s\n', ev2str(eig(prj.A)));

p = prj.physical;
itot = p.ig * p.if;
Jeg  = p.Je + p.Jg / itot^2;
Jv   = p.Jw + p.mv * p.rw^2;
fprintf('itot = ig*if = %.6f ;  Jeg = Je + Jg/itot^2 = %.6f ;  Jv = Jw + mv*rw^2 = %.6f\n', itot, Jeg, Jv);
Afix = [ -(p.be + p.bf/itot^2)/Jeg,  p.bf/(itot*Jeg),  -p.kf/(itot*Jeg);
          p.bf/(itot*Jv),           -(p.bf + p.ba)/Jv,  p.kf/Jv;
          1/itot,                   -1,                  0 ];
Bfix = [1/Jeg; 0; 0];
pm('A (CT, derived from the theme equations)', Afix);
pm('B (derived)', Bfix);
dA = Afix - prj.A;
fprintf('max |A_derived - A_coded| = %.4g   rel = %.4g\n', max(abs(dA(:))), norm(dA(:))/norm(Afix(:)));
fprintf('element-wise difference (derived - coded):\n');
pm('dA      ', dA);
fprintf('eig(A_derived) = %s\n', ev2str(eig(Afix)));
wn = sqrt(p.kf*(1/(itot^2*Jeg) + 1/Jv));
fprintf('analytic torsional (shuffle) mode: omega_n = sqrt(kf*(1/(itot^2*Jeg)+1/Jv)) = %.4f rad/s = %.4f Hz\n', wn, wn/(2*pi));
fprintf('eig(A_coded)  magnitudes |.| = %s\n', mat2str(abs(eig(prj.A)), 6));
fprintf('eig(A_derived) magnitudes |.| = %s\n', mat2str(abs(eig(Afix)), 6));

sfix = ss(Afix, Bfix, prj.C, prj.D);
sfixd = c2d(sfix, prj.Ts, 'zoh');
structCheck(prj.Ad, prj.Bd, prj.Cd, 'project  A as coded   (DT)');
[dAd, dBd, dCd, ~] = ssdata(sfixd);
structCheck(dAd, dBd, dCd, 'project  A as derived (DT)');
fh = figure('Visible','off','Position',[80 80 1000 380]);
tqc = linspace(0, 8, 4001);
tqd = 0:prj.Ts:8;
[yA, ~] = step(prj.ssc, tqc);   [yB, ~] = step(sfix, tqc);
[yC, ~] = step(prj.ssd, tqd);   [yD, ~] = step(sfixd, tqd);
subplot(1,2,1); hold on; grid on;
plot(tqc, yA, '-', 'LineWidth', 1.4); plot(tqc, yB, '--', 'LineWidth', 1.4);
title('Drivetrain CT step response: A as coded vs A as derived');
xlabel('t (s)'); ylabel('\omega_w (rad/s)'); legend('coded JSON','derived','Location','best');
subplot(1,2,2); hold on; grid on;
plot(tqd, yC, '-', 'LineWidth', 1.4); plot(tqd, yD, '--', 'LineWidth', 1.4);
title(sprintf('Discrete (T_s = %.2f s, ZOH)', prj.Ts));
xlabel('t (s)'); ylabel('\omega_w (rad/s)'); legend('coded','derived','Location','best');
fprintf('step response (output 1 = omega_w): coded DC gain = %.4g , derived DC gain = %.4g\n', ...
    dcgain(prj.ssc), dcgain(sfix));
savefig(fh, 'f02_proj_model_coded_vs_derived');

fh = figure('Visible','off','Position',[80 80 1000 380]);
[yE, ~] = step(prj.ssc, tqc);   [yF, ~] = step(prj.ssd, tqd);
subplot(1,2,1); hold on; grid on;
plot(tqc, yE, '-', 'LineWidth', 1.4);
title('Drivetrain model validation: CT step (coded JSON)');
xlabel('t (s)'); ylabel('\omega_w');
subplot(1,2,2); hold on; grid on;
plot(tqd, yF, '-', 'LineWidth', 1.4);
title(sprintf('The same model discretised (ZOH, T_s = %.2f s)', prj.Ts));
xlabel('t (s)'); ylabel('\omega_w');
savefig(fh, 'f03_proj_model_validation');

%% --------------------------------------------------------------------- %
% 4. THE FOUR RUNS AS CALLED BY main.m (project), + laboratory set
%% --------------------------------------------------------------------- %
hdr('4. CLOSED-LOOP RUNS THROUGH runMPCStudy (exact main.m call pattern)');
horizon = 3;

labCases = { ...
 % name                             runMode          refMode      x0
 'lab_unc_zero',   'unconstrained', 'zero',  [2; 100]; ...
 'lab_unc_coded',  'unconstrained', 'coded', [0; 0];   ...
 'lab_con_zero',   'constrained',   'zero',  [2; 100]; ...
 'lab_con_coded',  'constrained',   'coded', [0; 0] };

prjCases = { ...
 'prj_unc_zero',   'unconstrained', 'zero',  [0; 10; 0]; ...
 'prj_unc_coded',  'unconstrained', 'coded', [0; 10; 0]; ...
 'prj_con_zero',   'constrained',   'zero',  [0; 10; 0]; ...
 'prj_con_coded',  'constrained',   'coded', [0; 10; 0] };

R_all = struct();
R_all = runCaseSet(R_all, labCases, lab, labJson, horizon);
R_all = runCaseSet(R_all, prjCases, prj, prjJson, horizon);

%% --------------------------------------------------------------------- %
% 5. GAIN / HORIZON / WEIGHT DIAGNOSTICS
%% --------------------------------------------------------------------- %
hdr('5. DIAGNOSTICS: prediction matrices, gain vs horizon, R sweep, stability');
diagnostics(lab, 3, 'laboratory');
diagnostics(prj, 3, 'project');

%% --------------------------------------------------------------------- %
% 6. CONSTRAINED QP DEEP DIVE + bound-formulation check
%% --------------------------------------------------------------------- %
hdr('6. CONSTRAINED QP: bound formulation check (absolute vs deviation bounds)');
qpDeepDive(prj, prjJson, 3);
qpDeepDive(lab, labJson, 3);

%% --------------------------------------------------------------------- %
% 7. TUNER + "what the intended behaviour looks like"
%% --------------------------------------------------------------------- %
hdr('7. WEIGHT TUNING (src/helpers/tuneMpcWeightsFromJson) AND RE-RUN');
whatIf(prj, prjJson, 3);

fprintf('\n=== mx_report_experiments finished OK ===\n');
end

% ======================================================================= %
%                                helpers
% ======================================================================= %

function hdr(txt)
fprintf('\n---------------- %s ----------------\n', txt);
end

function d = figdir(varargin)
persistent D
if nargin >= 1 && ~isempty(varargin{1}); D = varargin{1}; end
d = D;
end

function pm(name, M)
fprintf('%s (%dx%d):\n', name, size(M,1), size(M,2));
for i = 1:size(M,1)
    fprintf('   [ %s ]\n', strjoin(arrayfun(@(x) sprintf('%12.6g', x), M(i,:), 'UniformOutput', false), ' '));
end
end

function structCheck(Ad, Bd, Cd, tag)
% Course chapter 1 structural conditions and chapter 3.1 target-equation rank.
nx = size(Ad, 1); m = size(Bd, 2); pOut = size(Cd, 1);
fprintf('[%s] rank ctrb(Ad,Bd) = %d / %d  (full rank => completely controllable => stabilizable)\n', ...
    tag, rank(ctrb(Ad, Bd)), nx);
fprintf('[%s] rank obsv(Ad,Cd) = %d / %d  (full rank => completely observable => detectable)\n', ...
    tag, rank(obsv(Ad, Cd)), nx);
M = [(eye(nx) - Ad), -Bd; Cd, zeros(pOut, m)];
fprintf('[%s] target matrix [(I-Ad) -Bd; Cd 0] is %dx%d, rank %d, full COLUmn rank = %d   (#inputs %d vs #outputs %d)\n', ...
    tag, size(M,1), size(M,2), rank(M), size(M,2), m, pOut);
end

function s = ev2str(v)
parts = arrayfun(@(z) sprintf('%.6g%+0.6gj', real(z), imag(z)), v, 'UniformOutput', false);
s = strjoin(parts, '  |  ');
end

function sysout(sys)
[num, den] = tfdata(sys, 'v');
fprintf('   num = %s\n', mat2str(num, 8));
fprintf('   den = %s\n', mat2str(den, 8));
end

function s = loadScenario(jsonFile)
txt = fileread(jsonFile);
cfg = jsondecode(txt);
phys = cfg.physical;
s.physical = phys;
s.A = resolveJsonSSModel(cfg.stateSpace.A, phys);
s.B = resolveJsonSSModel(cfg.stateSpace.B, phys);
s.C = resolveJsonSSModel(cfg.stateSpace.C, phys);
s.D = resolveJsonSSModel(cfg.stateSpace.D, phys);
s.P = cfg.penalMatrices.P; s.Q = cfg.penalMatrices.Q; s.R = cfg.penalMatrices.R;
s.u_min = cfg.constraints.u_min; s.u_max = cfg.constraints.u_max;
s.y_min = cfg.constraints.y_min; s.y_max = cfg.constraints.y_max;
s.refZero = cfg.constraints.referencesZero;
s.refCoded = cfg.constraints.referencesCoded;
if contains(jsonFile, 'laboratory'); s.Ts = 0.02; s.sim_T = 2;
    s.uLabel = 'armature voltage u (V)'; s.yLabel = '\omega (rad/s)'; s.xLabel = '[i_a (A); \omega (rad/s)]';
else; s.Ts = 0.01; s.sim_T = 30;
    s.uLabel = 'engine torque u = T_e (Nm)'; s.yLabel = '\omega_w (rad/s)'; s.xLabel = '[\omega_e; \omega_w; axle wrap x_3]';
end
s.ssc = ss(s.A, s.B, s.C, s.D);
s.ssd = c2d(s.ssc, s.Ts, 'zoh');
s.Ad = s.ssd.A; s.Bd = s.ssd.B; s.Cd = s.ssd.C;
end

function out = runCaseSet(out, cases, scn, jsonFile, N)
for i = 1:size(cases,1)
    name = cases{i,1}; runMode = cases{i,2}; refMode = cases{i,3}; x0 = cases{i,4};
    fprintf('\n>> runMPCStudy(Ts=%.3f, sim_T=%.1f, x0=[%s], %s, %s, N=%d)\n', ...
        scn.Ts, scn.sim_T, strtrim(sprintf('%g ', x0)), name, refMode, N);
    t0 = tic;
    before = findall(0, 'Type', 'Figure');
    repoOk = true;
    try
        res = runMPCStudy(scn.Ts, scn.sim_T, x0, jsonFile, runMode, refMode, N);
    catch e
        repoOk = false; res = struct();
        fprintf('   !! runMPCStudy() itself FAILED [%s]: %s\n', e.identifier, e.message);
        if contains(e.identifier, 'mtimes:DimensionsMismatch') || contains(e.message, 'dimensions')
            fprintf('      (this is a repo defect, not a harness defect: KMPC = -(G\F) is %dx%d\n', N*size(scn.Bd,2), N*size(scn.Bd,2));
            fprintf('       while the state x is %dx1; the product only exists when nx = N*nu)\n', size(scn.Ad,1));
        end
    end
    news = setdiff(findall(0, 'Type', 'Figure'), before);
    for k = 1:numel(news)
        if numel(news) == 1
            savefig(news(k), ['case_' name]);
        else
            savefig(news(k), ['case_' name '_' num2str(k)]);
        end
    end
    fprintf('   wall time: %.2f s ; figures captured: %d\n', toc(t0), numel(news));
    if isfield(res, 'KMPC')
        fprintf('   KMPC returned by buildMpcMatrices = -(G\\F): size %dx%d  (nx=%d, N*nu=%d)\n', ...
            size(res.KMPC,1), size(res.KMPC,2), size(scn.Ad,1), N*size(scn.Bd,2));
        fprintf('   K_MPC (full block)   = %s\n', mat2str(res.KMPC, 6));
        fprintf('   K1 = first row (course law) = %s\n', mat2str(res.KMPC(1,:), 6));
        fprintf('   eig(Ad+Bd*K1) = %s\n', ev2str(eig(scn.Ad + scn.Bd*res.KMPC(1,:))));
    end
    % Re-build everything independently (identical maths) so the harness still has
    % targets/signals/metrics even when the repository function itself fails.
    [phi, gamma, G, F, K] = buildMpcMatrices(scn.Ad, scn.Bd, N, scn.P, scn.Q, scn.R);
    refSchedule = resolveJsonSSModel(scenario_ref(scn, refMode), scn.physical, scn.Ts);
    [xInf, uInf] = solveReferenceSchedule(scn.Ad, scn.Bd, scn.Cd, refSchedule);
    refHist = refHistory(refSchedule, scn.sim_T, scn.Ts);
    if isfield(res, 'refSchedule') && ~isempty(res.refSchedule) && isfield(res, 'xInf')
        fprintf('   ref schedule (runMPCStudy)  : %s\n', ref2str(res.refSchedule));
        fprintf('   x_inf per segment (repo)    : %s\n', cellmat2str(res.xInf));
        fprintf('   u_inf per segment (repo)    : %s\n', cellmat2str(res.uInf));
    end
    fprintf('   ref schedule (harness)      : %s\n', ref2str(refSchedule));
    fprintf('   x_inf per segment (harness) : %s\n', cellmat2str(xInf));
    fprintf('   u_inf per segment (harness) : %s\n', cellmat2str(uInf));
    if isfield(res, 'xInf') && ~isempty(res.xInf)
        ex = 0;
        for q = 1:min(numel(xInf), numel(res.xInf))
            ex = max(ex, max(abs(double(xInf{q}) - double(res.xInf{q}))));
        end
        fprintf('   repo vs harness steady-state targets: max|dx_inf| = %.3g\n', ex);
    end
    if strcmp(runMode, 'unconstrained')
        if repoOk && isfield(res, 'unconstrained')
            xh = res.unconstrained.xHist; uh = res.unconstrained.uHist;
            yh = res.unconstrained.yHist; tt = res.unconstrained.t;
        else
            fprintf('   -> re-simulating with the COURSE first-move law u = u_inf + K1*(x-x_inf):\n');
            [xh, uh, yh, tt] = simUnconstrainedCorrect(scn, K(1,:), x0, refSchedule, xInf, uInf, scn.sim_T, scn.Ts);
        end
    else
        [Jqp, cvec, W] = buildConstraintMatrices(scn.Ad, scn.Bd, scn.Cd, N, phi, gamma, ...
            scn.u_min, scn.u_max, scn.y_min, scn.y_max);
        if isfield(res, 'constrained')
            e1 = max(abs(Jqp(:) - res.constrained.Jqp(:)));
            e2 = max(abs(cvec(:) - res.constrained.cvec(:)));
            e3 = max(abs(W(:) - res.constrained.W(:)));
            fprintf('   constraint stack vs runMPCStudy: dJ=%.3g dc=%.3g dW=%.3g (size %dx%d)\n', ...
                e1, e2, e3, size(Jqp,1), size(Jqp,2));
        end
        ws = warning('off','all');
        [xh, uh, yh, tt] = simulateAndPlotMPC_QP(scn.Ad, scn.Bd, scn.C, G, F, Jqp, cvec, W, ...
            x0, refSchedule, xInf, uInf, scn.sim_T, scn.Ts);
        warning(ws);
        qf = setdiff(findall(0, 'Type', 'Figure'), before);
        for k = 1:numel(qf)
            if numel(qf) == 1
                savefig(qf(k), ['case_' name '_qp']);
            else
                savefig(qf(k), ['case_' name '_qp_' num2str(k)]);
            end
        end
        [tmpres, nfail] = qpLoop(G, F, Jqp, cvec, W, scn, x0, refSchedule, xInf, uInf, false);
        if numel(xh) == numel(tmpres.xh) && numel(uh) == numel(tmpres.uh)
            eX = max(abs(xh(:) - tmpres.xh(:)));
            eU = max(abs(uh(:) - tmpres.uh(:)));
            fprintf('   harness qpLoop (same formulation) vs repo simulateAndPlotMPC_QP: dx=%.3g du=%.3g\n', eX, eU);
        else
            fprintf('   harness qpLoop vs repo loop: different history lengths (%d vs %d state elements)\n', ...
                numel(xh), numel(tmpres.xh));
        end
        fprintf('   QP infeasible/failure count (harness loop): %d of %d steps\n', nfail, round(scn.sim_T/scn.Ts));
    end
    if strcmp(runMode, 'unconstrained') && ~(repoOk && isfield(res, 'unconstrained'))
        fh = figure('Visible','off','Position',[60 60 1000 380]);
        subplot(1,2,1); hold on; grid on;
        plot(tt, yh, '-', 'LineWidth', 1.4); plot(tt, refHist, '--', 'LineWidth', 1.2);
        title(sprintf('%s: output vs reference (course first-move law)', name));
        xlabel('t (s)'); ylabel(scn.yLabel); legend('y', 'r', 'Location', 'best');
        subplot(1,2,2); hold on; grid on;
        stairs(tt(1:end-1), uh, '-', 'LineWidth', 1.3);
        yline(scn.u_max, '--'); yline(scn.u_min, '--');
        title(sprintf('%s: applied input u(k)', name));
        xlabel('t (s)'); ylabel(scn.uLabel); legend('u', 'u_{max}', 'u_{min}', 'Location', 'best');
        savefig(fh, ['case_' name '_course']);
    end
    m = metrics(tt, xh, yh, uh, refHist, scn);
    fprintf('   METRICS  IAE=%.4g ISE=%.4g e(end)=%.4g  TV(u)=%.4g max|u|=%.4g max|y|=%.4g  n_du>1=%d\n', ...
        m.IAE, m.ISE, m.e_end, m.TVu, m.maxu, m.maxy, m.ndu);
    fprintf('            u bound [%g, %g] violated: %d samples ; y bound [%g, %g] violated: %d samples\n', ...
        scn.u_min, scn.u_max, m.uviol, scn.y_min, scn.y_max, m.yviol);
    out.(name) = struct('xh', xh, 'uh', uh, 'yh', yh, 't', tt, 'ref', refHist, 'm', m, ...
        'G', G, 'F', F, 'K', K, 'xInf', xInf, 'uInf', uInf);
end
end

function r = scenario_ref(scn, refMode)
if strcmp(refMode, 'zero'); r = scn.refZero; else; r = scn.refCoded; end
end

function [xh, uh, yh, tt] = simUnconstrainedCorrect(scn, K1, x0, refSchedule, xInf, uInf, sim_T, Ts)
% SIMUNCONSTRAINEDEXACT  Same loop as src/helpers/simulateAndPlotMPC.m but with
% the course first-move gain K1 = -(G\F)(1,:) instead of the full (N*nu)x(N*nu) block,
% so it also runs when nx ~= N*nu (e.g. the laboratory plant with N = 3).
nSteps = round(sim_T / Ts);
tt = 0:Ts:sim_T;
nx = size(scn.Ad, 1); ny = size(scn.Cd, 1);
xh = zeros(nx, nSteps + 1); uh = zeros(1, nSteps); yh = zeros(ny, nSteps + 1);
xh(:,1) = x0(:);
yh(:,1) = scn.Cd * xh(:,1);
refSteps = zeros(numel(refSchedule), 1);
for i = 1:numel(refSchedule)
    if isfield(refSchedule(i), 'sampleStep')
        refSteps(i) = refSchedule(i).sampleStep;
    else
        refSteps(i) = round(refSchedule(i).time / Ts);
    end
end
for k = 1:nSteps
    refIdx = find(refSteps <= (k - 1), 1, 'last');
    if isempty(refIdx); refIdx = 1; end
    xi = xInf{refIdx}; ui = uInf{refIdx};
    x = xh(:,k);
    uh(k) = ui + K1 * (x - xi);
    xNext = scn.Ad * x + scn.Bd * uh(k);
    xh(:,k+1) = xNext;
    yh(:,k+1) = scn.Cd * xNext;
end
end

function hist = refHistory(refSchedule, sim_T, Ts)
nSteps = round(sim_T/Ts);
steps = [refSchedule.sampleStep];
vals  = vertcat(refSchedule.value);
hist = zeros(size(vals,2), nSteps+1);
for k = 1:nSteps+1
    idx = find(steps <= (k-1), 1, 'last');
    if isempty(idx); idx = 1; end
    hist(:,k) = vals(idx,:).';
end
end

function s = ref2str(refS)
parts = arrayfun(@(i) sprintf('t=%.3g -> %s', refS(i).time, ...
    mat2str(refS(i).value, 6)), 1:numel(refS), 'UniformOutput', false);
s = strjoin(parts, ' ; ');
end

function s = cellmat2str(c)
parts = cellfun(@(z) mat2str(double(z(:)).', 6), c, 'UniformOutput', false);
s = strjoin(parts, ' ; ');
end

function m = metrics(t, xh, yh, uh, refHist, scn)
e = yh - refHist;
m.IAE = trapz(t, abs(e(1,:)));
m.ISE = trapz(t, e(1,:).^2);
m.e_end = e(1,end);
m.TVu = sum(abs(diff(uh)));
m.maxu = max(abs(uh));
m.maxy = max(abs(yh(1,:)));
m.ndu  = sum(abs(diff(uh)) > 1);
m.uviol = sum(uh > scn.u_max + 1e-9) + sum(uh < scn.u_min - 1e-9);
m.yviol = sum(yh(1,:) > scn.y_max + 1e-9) + sum(yh(1,:) < scn.y_min - 1e-9);
m.finalRef = refHist(1,end);
m.finalY   = yh(1,end);
m.xMaxAbs  = max(abs(xh), [], 2).';
end

function diagnostics(scn, N, tag)
nx = size(scn.Ad,1);
fprintf('\n[%s] cost matrices in use: eig(Q)=%s eig(P)=%s R=%g\n', tag, ...
    mat2str(eig(scn.Q), 6), mat2str(eig(scn.P), 6), scn.R);
fprintf('[%s] Q PD? %d ; P PD? %d ; P PSD? %d\n', tag, ...
    all(eig(scn.Q) > 0), all(eig(scn.P) > 0), all(eig(scn.P) >= -1e-12));
[phi, gamma, G, F, K] = buildMpcMatrices(scn.Ad, scn.Bd, N, scn.P, scn.Q, scn.R);
fprintf('[%s] N=%d: size(G)=%dx%d  cond(G)=%.4g  ||K_MPC||=%.6g\n', tag, N, size(G,1), size(G,2), cond(G), norm(K));
fprintf('[%s] DARE residual for P in use: ||A''PA - P - A''PB(B''PB+R)^-1 B''PA + Q|| = %.4g\n', tag, ...
    dareResidual(scn.Ad, scn.Bd, scn.Q, scn.R, scn.P));
Xlqr = dare(scn.Ad, scn.Bd, scn.Q, scn.R);
fprintf('[%s] DARE solution X_lqr = %s\n', tag, mat2str(Xlqr, 6));

Ns = 1:10;
Kmat = zeros(numel(Ns), nx);
cl = zeros(numel(Ns), 1);
for i = 1:numel(Ns)
    [~, ~, ~, ~, Ki] = buildMpcMatrices(scn.Ad, scn.Bd, Ns(i), scn.P, scn.Q, scn.R);
    Kmat(i,:) = Ki(1,:);      % first move only = the course K_MPC
    cl(i) = max(abs(eig(scn.Ad + scn.Bd*Ki(1,:))));
end
fprintf('[%s] K_MPC vs N:\n', tag);
for i = 1:numel(Ns)
    fprintf('   N=%2d  K=[%s]  max|eig(Ad+BdK)|=%.6f\n', Ns(i), ...
        strtrim(sprintf('%12.5g ', Kmat(i,:))), cl(i));
end

fh = figure('Visible','off','Position',[80 80 1000 380]);
subplot(1,2,1); hold on; grid on;
plot(Ns, Kmat, '-o');
klqr = dlqr(scn.Ad, scn.Bd, scn.Q, scn.R);
plot(Ns, repmat(-klqr, numel(Ns), 1), 'r--');   % u_lqr = -K x, same sign convention as K_MPC
title(sprintf('%s: MPC gain vs horizon N (Q,P,R from JSON)', tag));
xlabel('N'); ylabel('gain elements'); legend([repmat({'K_{MPC,i}(N)'},1,nx) repmat({'-K_{LQR,i}'},1,nx)], 'Location','best');
subplot(1,2,2); hold on; grid on;
plot(Ns, cl, '-o'); yline(1, 'r--');
title('closed-loop spectral radius \rho(A_d+B_dK_{MPC}(N))');
xlabel('N'); ylabel('\rho');
savefig(fh, ['f04_' tag '_gain_vs_horizon']);

if numel(scn.R) == 1
    Rs = [1e-2 1 1e2 1e4 1e6 1e8 1e10 1e12 1e13 1e14 scn.R];
    Ks = zeros(numel(Rs), nx); rad = zeros(numel(Rs),1);
    for i = 1:numel(Rs)
        [~, ~, ~, ~, Ki] = buildMpcMatrices(scn.Ad, scn.Bd, N, scn.P, scn.Q, Rs(i));
        Ks(i,:) = Ki(1,:); rad(i) = max(abs(eig(scn.Ad + scn.Bd*Ki(1,:))));
    end
    fprintf('[%s] R sweep (N=%d):\n', tag, N);
    for i = 1:numel(Rs)
        fprintf('   R=%10.4g  K=[%s]  rho=%.6f\n', Rs(i), ...
            strtrim(sprintf('%12.5g ', Ks(i,:))), rad(i));
    end
    fh = figure('Visible','off','Position',[80 80 1000 380]);
    semilogx(Rs, Ks, '-o'); grid on; hold on;
    semilogx(Rs, rad, 's--');
    title(sprintf('%s: effect of R on K_{MPC} (N=%d)', tag, N));
    xlabel('R'); ylabel('gain / spectral radius');
    legend([repmat({'K_{MPC,i}(R)'},1,nx) {'\rho(A_d+B_dK_1)'}], 'Location','best');
    savefig(fh, ['f05_' tag '_R_sweep']);
end
end

function res = dareResidual(Ad, Bd, Q, R, P)
M = Ad'*P*Ad - P - Ad'*P*Bd/(Bd'*P*Bd + R)*Bd'*P*Ad + Q;
res = norm(M, 'fro');
end

function qpDeepDive(scn, jsonFile, N)
tag = 'project';
if contains(jsonFile, 'laboratory'); tag = 'laboratory'; end
nx = size(scn.Ad,1);
refSchedule = resolveJsonSSModel(scn.refCoded, scn.physical, scn.Ts);
[xInf, uInf] = solveReferenceSchedule(scn.Ad, scn.Bd, scn.Cd, refSchedule);
x0 = zeros(nx,1); if strcmp(tag,'laboratory'); x0 = [0;0]; else; x0 = [0;10;0]; end
[phi, gamma, G, F, ~] = buildMpcMatrices(scn.Ad, scn.Bd, N, scn.P, scn.Q, scn.R);
[Jqp, cvec, W] = buildConstraintMatrices(scn.Ad, scn.Bd, scn.Cd, N, phi, gamma, ...
    scn.u_min, scn.u_max, scn.y_min, scn.y_max);

% Variant A: bound set applied to DEVIATIONS (as implemented in the repo)
[Ares, nfailA] = qpLoop(G, F, Jqp, cvec, W, scn, x0, refSchedule, xInf, uInf, false);
% Variant B: bound set applied to ABSOLUTE u, y (course-consistent)
[Afixres, nfailB] = qpLoop(G, F, Jqp, cvec, W, scn, x0, refSchedule, xInf, uInf, true);
fprintf('\n[%s] coded-ref constrained run, weights from JSON:\n', tag);
fprintf('   u_inf=%s  x_inf=%s\n', mat2str(double(uInf{end}(:)).',6), mat2str(double(xInf{end}(:)).',6));
fprintf('   variant A (bounds on deviations, repo formulation): max|u|=%.4g  max|y|=%.4g  QP failures=%d\n', ...
    Ares.maxu, Ares.maxy, nfailA);
fprintf('   variant B (bounds on absolutes, course formulation): max|u|=%.4g  max|y|=%.4g  QP failures=%d\n', ...
    Afixres.maxu, Afixres.maxy, nfailB);
fprintf('   bound offset M x_inf + E u_inf = %s\n', mat2str(boundOffset(scn, xInf, uInf), 6));

% Rate limit from the theme table (not implemented in src/): |du/dt| <= Te_delt
if isfield(scn.physical, 'Te_delt')
    d = scn.physical.Te_delt;
    perStep = d * scn.Ts;
    duA = diff(Ares.uh); duB = diff(Afixres.uh);
    fprintf('   theme rate limit |du/dt| <= %g  ->  |du| <= %g per sample\n', d, perStep);
    fprintf('   variant A: max|du| = %.4g (%d samples above limit)\n', max(abs(duA)), sum(abs(duA) > perStep+1e-12));
    fprintf('   variant B: max|du| = %.4g (%d samples above limit)\n', max(abs(duB)), sum(abs(duB) > perStep+1e-12));
end
end

function off = boundOffset(scn, xInf, uInf)
xI = double(xInf{end}(:)); uI = double(uInf{end}(:));
m = numel(uI); ny = size(scn.Cd,1); nx = numel(xI);
M0 = [zeros(m,nx); zeros(m,nx); -scn.Cd; scn.Cd];
E0 = [-eye(m); eye(m); zeros(2*ny, m)];
off = M0*xI + E0*uI;
end

function [res, nfail] = qpLoop(G, F, Jqp, cvec, W, scn, x0, refSchedule, xInf, uInf, absoluteBounds)
nSteps = round(scn.sim_T/scn.Ts);
nx = size(scn.Ad,1);
m  = size(scn.Bd,2);
ny = size(scn.Cd,1);
xh = zeros(nx, nSteps+1); uh = zeros(1, nSteps); yh = zeros(ny, nSteps+1);
xh(:,1) = x0(:); yh(:,1) = scn.Cd*xh(:,1);
opts = optimoptions('quadprog', 'Display','off');
% Course form: M_i x_i + E_i u_i <= b_i with x_i = x_inf + dev, u_i = u_inf + dev
% -> the RHS constant becomes b_i - (M_i x_inf + E_i u_inf).  The repository keeps
% b_i unchanged, which bounds the DEVIATIONS instead of the absolute signals.
M0 = [zeros(m,nx); zeros(m,nx); -scn.Cd; scn.Cd];
E0 = [-eye(m); eye(m); zeros(2*ny, m)];
nfail = 0;
steps = [refSchedule.sampleStep];
for k = 1:nSteps
    idx = find(steps <= (k-1), 1, 'last'); if isempty(idx); idx = 1; end
    xi = double(xInf{idx}); ui = double(uInf{idx});
    x = xh(:,k);
    rhsC = cvec;
    if absoluteBounds; rhsC = cvec - (M0*xi + E0*ui); end
    [Uopt, ~, ef] = quadprog(G, F*(x-xi), Jqp, rhsC + W*(x-xi), [], [], [], [], [], opts);
    if ef <= 0 || isempty(Uopt); nfail = nfail + 1; Uopt = zeros(size(G,1),1); end
    u = Uopt(1) + ui;
    uh(k) = u;
    xh(:,k+1) = scn.Ad*x + scn.Bd*u;
    yh(:,k+1) = scn.Cd*xh(:,k+1);
end
res.maxu = max(abs(uh)); res.maxy = max(abs(yh(1,:)));
res.uh = uh; res.yh = yh; res.xh = xh;
end

function whatIf(scn, jsonFile, N)
tag = 'project';
if contains(jsonFile, 'laboratory'); tag = 'laboratory'; end
x0 = [0;10;0]; if strcmp(tag,'laboratory'); x0 = [2;100]; end
fprintf('\n[%s] running the repo weight tuner (this can take a while)...\n', tag);
t0 = tic;
try
    [Pt, Qt, Rt, wBest] = tuneMpcWeightsFromJson(jsonFile, scn.Ts, scn.sim_T, x0, "coded", N);
    fprintf('   tuner finished in %.1f s\n', toc(t0));
    pm('Q_tuned', Qt); pm('P_tuned', Pt); fprintf('   R_tuned = %g  (was %g)\n', Rt, scn.R);
    fprintf('   wBest = %s\n', mat2str(wBest, 6));
catch e
    fprintf('   tuner failed: %s\n', e.message);
    Pt = scn.P; Qt = diag([1 1 1]); Rt = 1e4;
    if strcmp(tag,'project'); Qt = diag([1 1 1e3]); end
    fprintf('   fallback weights: R=%g\n', Rt);
end

refSchedule = resolveJsonSSModel(scn.refCoded, scn.physical, scn.Ts);
[xInf, uInf] = solveReferenceSchedule(scn.Ad, scn.Bd, scn.Cd, refSchedule);
refHist = refHistory(refSchedule, scn.sim_T, scn.Ts);

combos = { 'json weights, deviation bounds (repo)', scn.P, scn.Q, scn.R, false; ...
           'json weights, absolute bounds',        scn.P, scn.Q, scn.R, true;  ...
           'tuned weights, deviation bounds',      Pt, Qt, Rt, false;          ...
           'tuned weights, absolute bounds',       Pt, Qt, Rt, true };
names = zeros(numel(combos),1);
store = cell(1, numel(combos));
for i = 1:numel(combos)
    [phi, gamma, G, F, K] = buildMpcMatrices(scn.Ad, scn.Bd, N, combos{i,2}, combos{i,3}, combos{i,4});
    [Jqp, cvec, W] = buildConstraintMatrices(scn.Ad, scn.Bd, scn.Cd, N, phi, gamma, ...
        scn.u_min, scn.u_max, scn.y_min, scn.y_max);
    [res, nfail] = qpLoop(G, F, Jqp, cvec, W, scn, x0, refSchedule, xInf, uInf, combos{i,5});
    e = res.yh(1,:) - refHist(1,:);
    t = (0:numel(res.yh)-1)*scn.Ts;
    fprintf('   %-42s IAE=%9.4g  max|u|=%8.4g  max|y|=%9.4g  yviol=%d  QPfail=%d  rho_cl(uncon)=%.5f\n', ...
        combos{i,1}, trapz(t, abs(e)), res.maxu, res.maxy, ...
        sum(res.yh(1,:) > scn.y_max+1e-9)+sum(res.yh(1,:) < scn.y_min-1e-9), nfail, ...
        max(abs(eig(scn.Ad + scn.Bd*K(1,:)))));
    store{i} = res;
end

fh = figure('Visible','off','Position',[80 80 1100 420]);
hold on; grid on;
cols = [0 0.45 0.74; 0 0.75 0.75; 0.85 0.33 0.10; 0.6 0.2 0.7];
ln = gobjects(numel(store),1);
for i = 1:numel(store)
    t = (0:numel(store{i}.yh)-1)*scn.Ts;
    ln(i) = plot(t, store{i}.yh(1,:), 'LineWidth', 1.3, 'Color', cols(i,:));
end
href = plot(t, refHist(1,:), 'k--', 'LineWidth', 1.6);
legend([ln; href], [{combos{:,1}}'; {'reference'}], 'Location','best');
title(sprintf('%s: constrained MPC, weight + bound-formulation comparison (N=%d)', tag, N));
xlabel('t (s)'); ylabel('y (output)');
savefig(fh, ['f06_' tag '_weights_and_bounds']);

fh = figure('Visible','off','Position',[80 80 1100 420]);
hold on; grid on;
for i = 1:numel(store)
    t = (0:numel(store{i}.uh)-1)*scn.Ts;
    stairs(t, store{i}.uh, 'LineWidth', 1.3, 'Color', cols(i,:));
end
yline(scn.u_max, 'r--'); yline(scn.u_min, 'r--');
if isfield(scn.physical,'Te_max'); yline(scn.physical.Te_max, 'm:'); yline(0, 'k:'); end
legend([combos{:,1}]', 'u_{max}', 'u_{min}', 'T_{e,max} (theme)', '0 (theme lower bound)', 'Location','best');
title(sprintf('%s: control signal u for the four variants', tag));
xlabel('t (s)'); ylabel('u');
savefig(fh, ['f07_' tag '_weights_and_bounds_u']);
end

function savefig(fh, name)
D = figdir();
try
    exportgraphics(fh, fullfile(D, [name '.png']), 'Resolution', 160);
catch e
    try
        saveas(fh, fullfile(D, [name '.png']));
    catch e2
        fprintf('   !! figure save failed (%s / %s)\n', e.message, e2.message);
    end
end
close(fh);
end

% ---------------- local copies of the repo builders (kept verbatim) ----- %
function [phi, gamma, G, F, KMPC] = buildMpcMatrices(Ad, Bd, N, P, Q, R)
nx = size(Ad, 1);
nu = size(Bd, 2);
phi = zeros(N * nx, nx);
gamma = zeros(N * nx, N * nu);
for i = 1:N
    rowIdx = (i - 1) * nx + (1:nx);
    phi(rowIdx, :) = Ad^i;
    for j = 1:i
        colIdx = (j - 1) * nu + (1:nu);
        gamma(rowIdx, colIdx) = Ad^(i - j) * Bd;
    end
end
omega = [];
for i = 1:N - 1
    omega = blkdiag(omega, Q);
end
omega = blkdiag(omega, P);
psi = [];
for i = 1:N
    psi = blkdiag(psi, R);
end
G = 2 * (psi + gamma' * omega * gamma);
F = 2 * gamma' * omega * phi;
KMPC = -(G \ F);
end

function [Jqp, cvec, W] = buildConstraintMatrices(Ad, Bd, Cd, N, phi, gamma, u_min, u_max, y_min, y_max)
m = size(Bd, 2);
ny = size(Cd, 1);
nx = size(Ad, 1);
M0 = [zeros(m, nx); zeros(m, nx); -Cd; Cd];
E0 = [-eye(m); eye(m); zeros(2 * ny, m)];
b0 = [-u_min; u_max; -y_min; y_max];
M = cell(N + 1, 1);
for k = 1:N + 1
    M{k} = M0;
end
E = cell(N + 1, 1);
for k = 1:N
    E{k} = E0;
end
E{N + 1} = zeros(size(E0));
b = cell(N + 1, 1);
for k = 1:N + 1
    b{k} = b0;
end
rM = size(M{1}, 1);
cM = size(M{1}, 2);
Delta = [M{1}; zeros(N * rM, cM)];
Upsilon = [];
paddUps = zeros(size(M{1}, 1), size(M{1}, 2) * N);
for k = 2:N + 1
    Upsilon = blkdiag(Upsilon, M{k});
end
Upsilon = [paddUps; Upsilon];
Epsilon = [];
paddEps = zeros(size(E{1}, 1), size(E{1}, 2) * N);
for k = 1:N
    Epsilon = blkdiag(Epsilon, E{k});
end
Epsilon = [Epsilon; paddEps];
cvec = cell2mat(b);
Jqp = Upsilon * gamma + Epsilon;
W = -Delta - Upsilon * phi;
end
