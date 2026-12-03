function [P, Q, R, wBest] = tunePQRWeightsFromJson_old(jsonFile, Ts, sim_T, x0, referenceMode, N)
%TUNEMPCWEIGHTSFROMJSON Tune diagonal MPC weights from JSON-defined model.

    if nargin < 2 || isempty(Ts)
        Ts = 0.02;
    end
    if nargin < 3 || isempty(sim_T)
        sim_T = 2;
    end
    if nargin < 4 || isempty(x0)
        x0 = [2; 100];
    end
    if nargin < 5 || isempty(referenceMode)
        referenceMode = "coded";
    end
    if nargin < 6 || isempty(N)
        N = 3;
    end

    cfg = jsondecode(fileread(char(jsonFile)));
    phys = cfg.physical;

    A = resolveJsonSSModel(cfg.stateSpace.A, phys);
    B = resolveJsonSSModel(cfg.stateSpace.B, phys);
    C = resolveJsonSSModel(cfg.stateSpace.C, phys);

    if isfield(cfg.stateSpace, 'D') && ~isempty(cfg.stateSpace.D)
        D = resolveJsonSSModel(cfg.stateSpace.D, phys);
    else
        D = zeros(size(C, 1), size(B, 2));
    end

    ssd = c2d(ss(A, B, C, D), Ts);
    Ad = ssd.A;
    Bd = ssd.B;
    Cd = ssd.C;

    x0 = x0(:);
    nx = size(Ad, 1);
    nu = size(Bd, 2);

    if numel(x0) ~= nx
        error('x0 must have %d elements to match the state dimension.', nx);
    end

    ref0Schedule = resolveJsonSSModel(cfg.constraints.referencesZero, phys, Ts);
    refCodeSchedule = resolveJsonSSModel(cfg.constraints.referencesCoded, phys, Ts);

    switch lower(string(referenceMode))
        case "zero"
            refSchedule = ref0Schedule;
        case "coded"
            refSchedule = refCodeSchedule;
        otherwise
            error('Unknown referenceMode: %s', referenceMode);
    end

    [xInf0, uInf0] = solveReferenceSchedule(Ad, Bd, Cd, ref0Schedule);
    [xInfCode, uInfCode] = solveReferenceSchedule(Ad, Bd, Cd, refCodeSchedule);

    xInf0 = forceNumericColumn(xInf0, nx, "xInf0");
    uInf0 = forceNumericColumn(uInf0, nu, "uInf0");
    xInfCode = forceNumericColumn(xInfCode, nx, "xInfCode");
    uInfCode = forceNumericColumn(uInfCode, nu, "uInfCode");

    switch lower(string(referenceMode))
        case "zero"
            xInf = xInf0;
            uInf = uInf0;
        case "coded"
            xInf = xInfCode;
            uInf = uInfCode;
    end

    if isfield(cfg, 'penalMatrices') && isfield(cfg.penalMatrices, 'Q')
        Q0 = cfg.penalMatrices.Q;
        if isvector(Q0)
            qInit = abs(Q0(:));
        else
            qInit = abs(diag(Q0));
        end
    else
        qInit = ones(nx, 1);
    end

    if isfield(cfg, 'penalMatrices') && isfield(cfg.penalMatrices, 'P')
        P0 = cfg.penalMatrices.P;
        if isvector(P0)
            pInit = abs(P0(:));
        else
            pInit = abs(diag(P0));
        end
    else
        pInit = 10 * qInit;
    end

    if isfield(cfg, 'penalMatrices') && isfield(cfg.penalMatrices, 'R')
        R0 = cfg.penalMatrices.R;
        if isvector(R0)
            rInit = abs(R0(:));
        else
            rInit = abs(diag(R0));
        end
    else
        rInit = ones(nu, 1);
    end

    w0 = log10([qInit; pInit; rInit]);

    obj = @(w) mpcWeightCostFromJson( ...
        w, Ad, Bd, Cd, x0, refSchedule, xInf, uInf, sim_T, Ts, N);

    opts = optimset('Display', 'iter', 'TolX', 1e-2, 'MaxIter', 200);
    wBest = fminsearch(obj, w0, opts);

    q = 10.^wBest(1:nx);
    p = 10.^wBest(nx + (1:nx));
    r = 10.^wBest(2 * nx + (1:nu));

    Q = diag(q);
    P = diag(p);
    if nu == 1
        R = r;
    else
        R = diag(r);
    end
end

function J = mpcWeightCostFromJson(w, Ad, Bd, Cd, x0, refSchedule, xInf, uInf, sim_T, Ts, N)
    nx = size(Ad, 1);
    nu = size(Bd, 2);

    q = 10.^w(1:nx);
    p = 10.^w(nx + (1:nx));
    r = 10.^w(2 * nx + (1:nu));

    Q = diag(q);
    P = diag(p);
    if nu == 1
        R = r;
    else
        R = diag(r);
    end

    [~, ~, ~, ~, KMPC] = buildMpcMatrices(Ad, Bd, N, P, Q, R);
    [xHist, uHist, yHist] = simulateClosedLoopMPC(Ad, Bd, Cd, KMPC, x0, refSchedule, xInf, uInf, sim_T, Ts);

    refHist = buildReferenceHistory(refSchedule, sim_T, Ts, size(Cd, 1));
    e = yHist - refHist;

    du = diff([uHist(:, 1), uHist], 1, 2);

    J = sum(e(:).^2) + 0.01 * sum(uHist(:).^2) + 0.1 * sum(du(:).^2);
end

function [xHist, uHist, yHist] = simulateClosedLoopMPC(Ad, Bd, Cd, KMPC, x0, refSchedule, xInf, uInf, sim_T, Ts)
    nSteps = round(sim_T / Ts);
    nx = size(Ad, 1);
    nu = size(Bd, 2);
    ny = size(Cd, 1);

    xInf = forceNumericColumn(xInf, nx, "xInf");
    uInf = forceNumericColumn(uInf, nu, "uInf");

    xHist = zeros(nx, nSteps + 1);
    uHist = zeros(nu, nSteps);
    yHist = zeros(ny, nSteps + 1);

    xHist(:, 1) = x0(:);
    yHist(:, 1) = Cd * xHist(:, 1);

    for k = 1:nSteps
        x = xHist(:, k);
        uPred = uInf + KMPC * (x - xInf);
        u = uPred(1:nu);

        uHist(:, k) = u;
        xNext = Ad * x + Bd * u;
        xHist(:, k + 1) = xNext;
        yHist(:, k + 1) = Cd * xNext;
    end
end

function refHist = buildReferenceHistory(refSchedule, sim_T, Ts, nOutputs)
    nSteps = round(sim_T / Ts);
    refHist = zeros(nOutputs, nSteps + 1);

    refSteps = [refSchedule.sampleStep];
    refValues = vertcat(refSchedule.value);

    for k = 1:nSteps + 1
        idx = find(refSteps <= (k - 1), 1, 'last');
        if isempty(idx)
            idx = 1;
        end
        refHist(:, k) = refValues(idx, :).';
    end
end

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

function x = forceNumericColumn(x, nExpected, name)
    if iscell(x)
        x = x{1};
    elseif isstruct(x)
        if isfield(x, 'value')
            x = x.value;
        else
            error('%s must be numeric, cell, or a struct with field "value".', name);
        end
    end

    x = double(x(:));

    if numel(x) ~= nExpected
        error('%s must have %d elements.', name, nExpected);
    end
end
