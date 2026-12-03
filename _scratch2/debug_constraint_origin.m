addpath(genpath(fullfile(fileparts(pwd), 'src', 'libraries')));

cases = {
    'laboratory', ...
        fullfile(fileparts(pwd), 'src', 'laboratory', 'laboratory_ss.json'), ...
        0.02, 2.0, [0; 0], 3;
    'project', ...
        fullfile(fileparts(pwd), 'src', 'project', 'project_ss.json'), ...
        0.01, 30.0, [0; 10; 0], 3
};

for cidx = 1:size(cases, 1)
    caseName = cases{cidx, 1};
    jsonFile = cases{cidx, 2};
    Ts = cases{cidx, 3};
    simT = cases{cidx, 4};
    x0 = cases{cidx, 5};
    N = cases{cidx, 6};

    cfg = jsondecode(fileread(jsonFile));
    phys = cfg.physical;
    A = resolveJsonSSModel(cfg.stateSpace.A, phys);
    B = resolveJsonSSModel(cfg.stateSpace.B, phys);
    C = resolveJsonSSModel(cfg.stateSpace.C, phys);
    D = resolveJsonSSModel(cfg.stateSpace.D, phys);
    ssd = c2d(ss(A, B, C, D), Ts);
    Ad = ssd.A;
    Bd = ssd.B;
    Cd = ssd.C;
    ref = resolveJsonSSModel(cfg.constraints.referencesCoded, phys, Ts);
    [xInf, uInf] = solveReferenceSchedule(Ad, Bd, Cd, ref);
    if strcmp(caseName, 'project')
        Aderived = localDerivedProjectA(phys);
        Bderived = [1 / (phys.Je + phys.Jg / (phys.ig * phys.if)^2); 0; 0];
        ssderived = c2d(ss(Aderived, Bderived, C, D), Ts);
        fprintf('\ncurrent project A (continuous time):\n');
        disp(A);
        fprintf('corrected project A (continuous time):\n');
        disp(Aderived);
        fprintf('A correction (corrected-current):\n');
        disp(Aderived - A);
        fprintf('current project B vs corrected B:\n');
        disp([B, Bderived]);
        [~, uInfDerived] = solveReferenceSchedule(ssderived.A, ssderived.B, ssderived.C, ref);
        fprintf('derived-equation uInf schedule for comparison: %.12g %.12g\n', ...
            cell2mat(uInfDerived));
    end

    [phi, gamma, G, F] = localMpcMatrices( ...
        Ad, Bd, N, cfg.penalMatrices.P, cfg.penalMatrices.Q, cfg.penalMatrices.R);
    [Jqp, cvec, W] = localConstraintMatrices( ...
        Ad, Bd, Cd, N, phi, gamma, ...
        cfg.constraints.u_min, cfg.constraints.u_max, ...
        cfg.constraints.y_min, cfg.constraints.y_max);

    nSteps = round(simT / Ts);
    x = x0(:);
    refSteps = [ref.sampleStep];
    uHist = zeros(1, nSteps);
    residualMin = inf;
    residualMax = -inf;
    failed = 0;
    firstViolation = [];

    for k = 1:nSteps
        refIdx = find(refSteps <= k - 1, 1, 'last');
        xi = x - xInf{refIdx};
        [Uopt, ~, exitflag] = quadprog( ...
            G, F * xi, Jqp, cvec + W * xi, ...
            [], [], [], [], [], optimoptions('quadprog', 'Display', 'off'));
        if exitflag <= 0 || isempty(Uopt)
            failed = failed + 1;
            Uopt = zeros(size(G, 1), 1);
        end
        correction = Uopt(1);
        u = correction + uInf{refIdx};
        uHist(k) = u;
        residualMin = min(residualMin, min(cvec + W * xi - Jqp * Uopt));
        residualMax = max(residualMax, max(cvec + W * xi - Jqp * Uopt));
        if (u < cfg.constraints.u_min || u > cfg.constraints.u_max) && isempty(firstViolation)
            firstViolation = struct('step', k, 'u', u, 'uInf', uInf{refIdx}, ...
                'correction', correction, 'ref', ref(refIdx).value);
        end
        x = Ad * x + Bd * u;
    end

    fprintf('\nCASE %s\n', caseName);
    fprintf('uInf schedule: ');
    fprintf('%.12g ', cell2mat(uInf));
    fprintf('\n');
    fprintf('u range: [%.12g, %.12g], configured: [%.12g, %.12g]\n', ...
        min(uHist), max(uHist), cfg.constraints.u_min, cfg.constraints.u_max);
    fprintf('QP failed steps: %d; inequality residual range: [%.3g, %.3g]\n', ...
        failed, residualMin, residualMax);
    if isempty(firstViolation)
        disp('first absolute-input violation: none');
    else
        fprintf('first absolute-input violation: step=%d time=%.3g ref=%g u=%.12g uInf=%.12g correction=%.12g\n', ...
            firstViolation.step, (firstViolation.step - 1) * Ts, ...
            firstViolation.ref, firstViolation.u, firstViolation.uInf, ...
            firstViolation.correction);
        [lowerRequired, upperRequired] = correctionBounds( ...
            cfg.constraints.u_min, cfg.constraints.u_max, firstViolation.uInf);
        fprintf('needed correction bounds for that target: [%.12g, %.12g]; current QP correction bound: [%.12g, %.12g]\n', ...
            lowerRequired, upperRequired, cfg.constraints.u_min, cfg.constraints.u_max);
    end
end

function [lowerRequired, upperRequired] = correctionBounds(uMin, uMax, uInf)
lowerRequired = uMin - uInf;
upperRequired = uMax - uInf;
end

function A = localDerivedProjectA(p)
itot = p.ig * p.if;
Jeg = p.Je + p.Jg / itot^2;
Jv = p.Jw + p.mv * p.rw^2;
A = [
    -(p.be / Jeg + p.bf / (Jeg * itot^2)), p.bf / (Jeg * itot), -p.kf / (Jeg * itot);
    p.bf / (Jv * itot), -(p.bf + p.ba) / Jv, p.kf / Jv;
    1 / itot, -1, 0
];
end

function [phi, gamma, G, F] = localMpcMatrices(Ad, Bd, N, P, Q, R)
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
end

function [Jqp, cvec, W] = localConstraintMatrices(Ad, Bd, Cd, N, phi, gamma, uMin, uMax, yMin, yMax)
m = size(Bd, 2);
ny = size(Cd, 1);
nx = size(Ad, 1);
M0 = [zeros(m, nx); zeros(m, nx); -Cd; Cd];
E0 = [-eye(m); eye(m); zeros(2 * ny, m)];
b0 = [-uMin; uMax; -yMin; yMax];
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
