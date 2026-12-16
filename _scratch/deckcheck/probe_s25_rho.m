function probe_s25_rho()
% Tiny probe: (1) which closed-loop polynomial reproduces the deck's GPC rho
% columns; (2) which S25 robustness test reproduces 0.153 / 0.305 and
% 0.002 / 0.005 (deck LONG S25).
clear; clc;
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
src  = fullfile(root, 'src');
addpath(genpath(src));
labSS = fullfile(src,'laboratory','laboratory_ss.json');
labIO = fullfile(src,'laboratory','laboratory_io.json');
prjSS = fullfile(src,'project','project_ss.json');
prjIO = fullfile(src,'project','project_io.json');

%% ---------- (1) GPC closed-loop rho conventions ----------
TsL = 0.02;
[A,B,d,C,D] = ioPolys(labIO, TsL);
fprintf('--- GPC rho variants, lambda sweep (deck: 0.37 0.53 0.63 0.78 0.90) ---\n');
for lam = [0.01 0.1 0.8 5 20]
    [R,S,~] = rstPolys(A,B,C,D,d,3,lam);
    rowRhoRow('lam', lam, A, B, d, R, S);
end
fprintf('--- GPC rho variants, hp sweep (deck: 0.750 0.626 0.615 0.604 0.604) ---\n');
for hp = [2 3 5 10 20]
    [R,S,~] = rstPolys(A,B,C,D,d,hp,0.8);
    rowRhoRow('hp ', hp, A, B, d, R, S);
end

%% ---------- (2) S25 robustness: which test? ----------
% combined perturbation, exactly as the harness calls it: perturb(lab, 'J'*1.3, 'R'*1.2)
fprintf('--- S25 lab, combined J*1.3 & R*1.2 (deck cells 0.153 and 0.305) ---\n');
rl = runMPCStudy(0.02, 2, [0;0], labSS, 'unconstrained', 'coded', 3);
pf = perturbPlant(labSS, struct('J',1.3,'R',1.2), 0.02);
fprintf('  plant J*1.3 R*1.2   eig = %s\n', mat2str(sort(abs(eig(pf.Ad)).'),4));
fprintf('  V1 nominal controller + perturbed plant + dist(-1V @0.5 s) : offset = %.4f\n', ...
      distSS(rl, pf.Ad, pf.Bd, pf.Cd, [0;0], 0.5, -1, 0.02, 2, [0 100; 1 200], rl.KMPC(1,:), rl.xInf, rl.uInf));
fprintf('  V2 nominal controller + perturbed plant, NO dist (100->200) : offset = %.4f\n', ...
      distSS(rl, pf.Ad, pf.Bd, pf.Cd, [0;0], Inf, 0, 0.02, 2, [0 100; 1 200], rl.KMPC(1,:), rl.xInf, rl.uInf));
pJ = perturbPlant(labSS, struct('J',1.3), 0.02);
pR = perturbPlant(labSS, struct('R',1.2), 0.02);
fprintf('  mismatch ONLY, no dist: J*1.3 -> %.4f   R*1.2 -> %.4f   J*1.3&R*1.2 -> %.4f\n', ...
      distSS(rl, pJ.Ad, pJ.Bd, pJ.Cd, [0;0], Inf, 0, 0.02, 2, [0 100; 1 200], rl.KMPC(1,:), rl.xInf, rl.uInf), ...
      distSS(rl, pR.Ad, pR.Bd, pR.Cd, [0;0], Inf, 0, 0.02, 2, [0 100; 1 200], rl.KMPC(1,:), rl.xInf, rl.uInf), ...
      distSS(rl, pf.Ad, pf.Bd, pf.Cd, [0;0], Inf, 0, 0.02, 2, [0 100; 1 200], rl.KMPC(1,:), rl.xInf, rl.uInf));
fprintf('  dist ONLY, nominal plant (reference)                         : offset = %.4f\n', ...
      distSS(rl, rl.Ad, rl.Bd, rl.Cd, [0;0], 0.5, -1, 0.02, 2, [0 100; 1 200], rl.KMPC(1,:), rl.xInf, rl.uInf));
fprintf('  single factors, dist: J*1.3 -> %.4f   R*1.2 -> %.4f\n', ...
      distSS(rl, perturbPlant(labSS, struct('J',1.3), 0.02).Ad, perturbPlant(labSS,struct('J',1.3),0.02).Bd, perturbPlant(labSS,struct('J',1.3),0.02).Cd, [0;0], 0.5,-1,0.02,2,[0 100;1 200], rl.KMPC(1,:), rl.xInf, rl.uInf), ...
      distSS(rl, perturbPlant(labSS, struct('R',1.2), 0.02).Ad, perturbPlant(labSS,struct('R',1.2),0.02).Bd, perturbPlant(labSS,struct('R',1.2),0.02).Cd, [0;0], 0.5,-1,0.02,2,[0 100;1 200], rl.KMPC(1,:), rl.xInf, rl.uInf));
fprintf('  single factors, NO dist: J*1.3 -> %.4f   R*1.2 -> %.4f\n', ...
      distSS(rl, perturbPlant(labSS, struct('J',1.3), 0.02).Ad, perturbPlant(labSS,struct('J',1.3),0.02).Bd, perturbPlant(labSS,struct('J',1.3),0.02).Cd, [0;0], Inf,0,0.02,2,[0 100;1 200], rl.KMPC(1,:), rl.xInf, rl.uInf), ...
      distSS(rl, perturbPlant(labSS, struct('R',1.2), 0.02).Ad, perturbPlant(labSS,struct('R',1.2),0.02).Bd, perturbPlant(labSS,struct('R',1.2),0.02).Cd, [0;0], Inf,0,0.02,2,[0 100;1 200], rl.KMPC(1,:), rl.xInf, rl.uInf));

% project, combined mv*1.25 & kf*0.8 (deck cells 0.002 and 0.005)
fprintf('--- S25 project, combined mv*1.25 & kf*0.8 (deck cells 0.002 and 0.005) ---\n');
cfgT = jsondecode(fileread(prjSS));
cfgT.penalMatrices.Q = diag([0 100 0]); cfgT.penalMatrices.P = diag([0 100 0]);
fT = fullfile(fileparts(mfilename('fullpath')), 'tmp_prj_tuned2.json');
fid = fopen(fT,'w'); c = cfgT.constraints;
if isnumeric(c.referencesZero),  cfgT.constraints.referencesZero  = mat2cell(c.referencesZero, 1, 2); end
if isnumeric(c.referencesCoded), cfgT.constraints.referencesCoded = mat2cell(c.referencesCoded, [1 1], 2); end
fwrite(fid, jsonencode(cfgT,'PrettyPrint',true)); fclose(fid);
rt = runMPCStudy(0.01, 30, [0;0;0], fT, 'unconstrained', 'coded', 100);
pfP = perturbPlant(prjSS, struct('mv',1.25,'kf',0.8), 0.01);
fprintf('  V1 retuned controller + perturbed plant + dist(-10 Nm @7.5 s, ref 20) : offset = %.4f\n', ...
      distSS(rt, pfP.Ad, pfP.Bd, pfP.Cd, [0;0;0], 7.5, -10, 0.01, 15, [0 20], rt.KMPC(1,:), rt.xInf, rt.uInf));
fprintf('  V2 retuned controller + perturbed plant, NO dist (ref 20)             : offset = %.4f\n', ...
      distSS(rt, pfP.Ad, pfP.Bd, pfP.Cd, [0;0;0], Inf, 0, 0.01, 15, [0 20], rt.KMPC(1,:), rt.xInf, rt.uInf));
fprintf('  V3 retuned controller + perturbed plant, NO dist, ref 20->50 (30 s)   : offset = %.4f\n', ...
      distSS(rt, pfP.Ad, pfP.Bd, pfP.Cd, [0;0;0], Inf, 0, 0.01, 30, [0 20; 15 50], rt.KMPC(1,:), rt.xInf, rt.uInf));
fprintf('  single factors + dist: mv*1.25 -> %.4f   kf*0.80 -> %.4f\n', ...
      distSS(rt, perturbPlant(prjSS,struct('mv',1.25),0.01).Ad, perturbPlant(prjSS,struct('mv',1.25),0.01).Bd, perturbPlant(prjSS,struct('mv',1.25),0.01).Cd, [0;0;0], 7.5,-10,0.01,15,[0 20], rt.KMPC(1,:), rt.xInf, rt.uInf), ...
      distSS(rt, perturbPlant(prjSS,struct('kf',0.80),0.01).Ad, perturbPlant(prjSS,struct('kf',0.80),0.01).Bd, perturbPlant(prjSS,struct('kf',0.80),0.01).Cd, [0;0;0], 7.5,-10,0.01,15,[0 20], rt.KMPC(1,:), rt.xInf, rt.uInf));
fprintf('  single factors, NO dist, ref 20: mv*1.25 -> %.4f   kf*0.80 -> %.4f\n', ...
      distSS(rt, perturbPlant(prjSS,struct('mv',1.25),0.01).Ad, perturbPlant(prjSS,struct('mv',1.25),0.01).Bd, perturbPlant(prjSS,struct('mv',1.25),0.01).Cd, [0;0;0], Inf,0,0.01,15,[0 20], rt.KMPC(1,:), rt.xInf, rt.uInf), ...
      distSS(rt, perturbPlant(prjSS,struct('kf',0.80),0.01).Ad, perturbPlant(prjSS,struct('kf',0.80),0.01).Bd, perturbPlant(prjSS,struct('kf',0.80),0.01).Cd, [0;0;0], Inf,0,0.01,15,[0 20], rt.KMPC(1,:), rt.xInf, rt.uInf));
fprintf('\nDone.\n');
end

function rowRhoRow(tag, v, A, B, d, R, S)
    AR = conv(A, R); ARD = conv(AR, [1 -1]); BS = conv(B, S);
    r = zeros(1,6);
    r(1) = rhoOf(ARD, BS, d);
    r(2) = rhoOf(ARD, BS, d+1);
    r(3) = rhoOf(ARD, BS, d+2);
    r(4) = rhoOf(AR,  BS, d);
    r(5) = rhoOf(AR,  BS, d+1);
    r(6) = rhoOfNoFlip(ARD, BS, d+1);
    fprintf('  %s = %-6.3g  rho: AD R D+|z^-(d)|=%.3f  +d+1=%.3f  +d+2=%.3f   AR+|z^-(d)=%.3f  +d+1=%.3f   noflip=%.3f\n', ...
        tag, v, r(1), r(2), r(3), r(4), r(5), r(6));
end

function r = rhoOf(p1, p2, sh)
    n1 = numel(p1); n2 = numel(p2);
    pb = [zeros(1,sh) p2];
    n = max(n1, numel(pb));
    q = [p1 zeros(1,n-n1)] + [pb zeros(1,n-numel(pb))];
    r = max(abs(roots(fliplr(q))));
end

function r = rhoOfNoFlip(p1, p2, sh)
    pb = [zeros(1,sh) p2];
    n = max(numel(p1), numel(pb));
    q = [p1 zeros(1,n-numel(p1))] + [pb zeros(1,n-numel(pb))];
    r = max(abs(roots(q)));
end

function [A,B,d,C,D] = ioPolys(ioFile, Ts)
    cfg = jsondecode(fileread(ioFile));
    num = resolveJsonSSModel(cfg.transferFunction.num, cfg.physical);
    den = resolveJsonSSModel(cfg.transferFunction.den, cfg.physical);
    tfd = c2d(tf(num(:).', den(:).'), Ts, 'zoh');
    [numd, dend] = tfdata(tfd, 'v');
    dend = dend/dend(1);
    first = find(abs(numd) > 1e-12, 1, 'first');
    d = first - 2;
    A = dend; B = numd(first:end);
    C = cfg.ioMPC.C(:).'; D = cfg.ioMPC.D(:).';
end

function [R,S,T] = rstPolys(A,B,C,D,d,hp,lam)
    hi = d+1; hc = hp-d;
    dio = solveDiophantineIO(A,B,C,D,d,hi,hp,hc);
    [R,S,T,~] = computeRST_IO(dio,C,d,hi,hp,hc,lam);
end

function p = perturbPlant(ssFile, fac, Ts)
    cfg = jsondecode(fileread(ssFile)); phys = cfg.physical;
    fn = fieldnames(fac);
    for i = 1:numel(fn), phys.(fn{i}) = phys.(fn{i})*fac.(fn{i}); end
    A = resolveJsonSSModel(cfg.stateSpace.A, phys);
    B = resolveJsonSSModel(cfg.stateSpace.B, phys);
    C = resolveJsonSSModel(cfg.stateSpace.C, phys);
    sd = c2d(ss(A,B,C,0), Ts);
    p.Ad = sd.A; p.Bd = sd.B; p.Cd = sd.C;
end

function K = buildMF(Ad, Bd, N, pen)
    [phi, gam, G, F, K] = localMF(Ad, Bd, N, pen.P, pen.Q, pen.R); %#ok<ASGLU>
end

function [phi, gam, G, F, K] = localMF(Ad, Bd, N, P, Q, R)
    nx = size(Ad,1); nu = size(Bd,2);
    phi = zeros(N*nx,nx); gam = zeros(N*nx,N*nu);
    for i = 1:N
        rr = (i-1)*nx + (1:nx); phi(rr,:) = Ad^i;
        for j = 1:i, cc = (j-1)*nu + (1:nu); gam(rr,cc) = Ad^(i-j)*Bd; end
    end
    om = []; for i = 1:N-1, om = blkdiag(om,Q); end, om = blkdiag(om,P);
    ps = []; for i = 1:N, ps = blkdiag(ps,R); end
    G = 2*(ps + gam'*om*gam); F = 2*gam'*om*phi; K = -(G\F);
end

function xi = ssTarget(Ad, Bd, C, r)
    nx = size(Ad,1); M = [eye(nx)-Ad, -Bd; C, zeros(size(C,1),size(Bd,2))];
    s = M \ [zeros(nx,1); r]; xi = {s(1:nx)};
end

function ui = ssTargetU(Ad, Bd, C, r)
    nx = size(Ad,1); M = [eye(nx)-Ad, -Bd; C, zeros(size(C,1),size(Bd,2))];
    s = M \ [zeros(nx,1); r]; ui = {s(nx+1:end)};
end

function off = distSS(res, Adp, Bdp, Cdp, x0, td, vd, Ts, simT, refTab, K, xInf, uInf)
    n = round(simT/Ts); x = x0(:); y = zeros(1,n+1);
    st = [res.refSchedule.sampleStep];
    for k = 1:n
        kref = find(st <= k-1, 1, 'last'); if isempty(kref), kref = 1; end
        xi = xInf; ui = uInf;
        if iscell(xi), xi = xi{kref}; ui = ui{kref}; end
        u = ui + K*(x - xi);
        if k*Ts > td, u = u + vd; end
        x = Adp*x + Bdp*u; y(k+1) = Cdp*x;
    end
    off = refTab(end,2) - y(end);
end

function off = distSSK(Ad, Bd, C, x0, td, vd, Ts, simT, r, K, xi, ui)
    n = round(simT/Ts); x = x0(:); y = zeros(1,n+1);
    for k = 1:n
        u = ui + K*(x - xi);
        if k*Ts > td, u = u + vd; end
        x = Ad*x + Bd*u; y(k+1) = C*x;
    end
    off = r - y(end);
end
