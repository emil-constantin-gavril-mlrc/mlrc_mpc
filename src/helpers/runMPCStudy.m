function results = runMPCStudy(Ts, sim_T, x0, jsonFile, runMode, referenceMode, N)
%MAIN Run unconstrained or constrained MPC for one scenario.
%
% results = main(Ts, sim_T, x0, jsonFile, runMode, referenceMode, N)
    
    if nargin < 1 || isempty(Ts)
        Ts = 0.02;
    end
    if nargin < 2 || isempty(sim_T)
        sim_T = 2;
    end
    if nargin < 3 || isempty(x0)
        x0 = [2; 100];
    end
    if nargin < 4 || isempty(jsonFile)
        jsonFile = "./laboratory/laboratory_ss.json";
    end
    if nargin < 5 || isempty(runMode)
        runMode = "unconstrained";
    end
    if nargin < 6 || isempty(referenceMode)
        referenceMode = "coded";
    end
    if nargin < 7 || isempty(N)
        N = 3;
    end
    
    cfg = jsondecode(fileread(char(jsonFile)));
    
    % State-space import from JSON
    phys = cfg.physical;
    A = resolveJsonSSModel(cfg.stateSpace.A, phys);
    B = resolveJsonSSModel(cfg.stateSpace.B, phys);
    C = resolveJsonSSModel(cfg.stateSpace.C, phys);
    D = resolveJsonSSModel(cfg.stateSpace.D, phys);
    
    % Continuous and discrete models
    ssc = ss(A, B, C, D);
    ssd = c2d(ssc, Ts);
    
    Ad = ssd.A;
    Bd = ssd.B;
    Cd = ssd.C;
    
    % Dimensions
    m = size(Bd, 2);
    ny = size(Cd, 1);
    nx = size(Ad, 1);
    
    % Time-varying reference schedules
    ref0Schedule = resolveJsonSSModel(cfg.constraints.referencesZero, phys, Ts);
    refCodeSchedule = resolveJsonSSModel(cfg.constraints.referencesCoded, phys, Ts);
    
    switch lower(string(referenceMode))
        case "zero"
            refSchedule = ref0Schedule;
        case "coded"
            refSchedule = refCodeSchedule;
        otherwise
            error("Unknown referenceMode: %s", referenceMode);
    end
    
    % Steady-state targets
    [xInf0, uInf0] = solveReferenceSchedule(Ad, Bd, Cd, ref0Schedule);
    [xInfCode, uInfCode] = solveReferenceSchedule(Ad, Bd, Cd, refCodeSchedule);
    
    switch lower(string(referenceMode))
        case "zero"
            xInf = xInf0;
            uInf = uInf0;
        case "coded"
            xInf = xInfCode;
            uInf = uInfCode;
    end
    
    % Cost matrices
    P = cfg.penalMatrices.P;
    Q = cfg.penalMatrices.Q;
    R = cfg.penalMatrices.R;
    
    [phi, gamma, G, F, KMPC] = buildMpcMatrices(Ad, Bd, N, P, Q, R);
    
    results = struct();
    results.cfg = cfg;
    results.ssc = ssc;
    results.ssd = ssd;
    results.Ad = Ad;
    results.Bd = Bd;
    results.Cd = Cd;
    results.KMPC = KMPC;
    results.refSchedule = refSchedule;
    results.xInf = xInf;
    results.uInf = uInf;
    
    switch lower(string(runMode))
        case "unconstrained"
            [xHist, uHist, yHist, t] = simulateAndPlotMPC( ...
                Ad, Bd, C, KMPC, x0, refSchedule, xInf, uInf, sim_T, Ts);
    
            results.runMode = "unconstrained";
            results.unconstrained = struct( ...
                "xHist", xHist, ...
                "uHist", uHist, ...
                "yHist", yHist, ...
                "t", t);
    
        case "constrained"
            u_min = cfg.constraints.u_min;
            u_max = cfg.constraints.u_max;
            y_min = cfg.constraints.y_min;
            y_max = cfg.constraints.y_max;
    
            [Jqp, cvec, W] = buildConstraintMatrices( ...
                Ad, Bd, Cd, N, phi, gamma, u_min, u_max, y_min, y_max);
    
            [xHist, uHist, yHist, t] = simulateAndPlotMPC_QP( ...
                Ad, Bd, C, G, F, Jqp, cvec, W, x0, refSchedule, xInf, uInf, sim_T, Ts);
    
            results.runMode = "constrained";
            results.constrained = struct( ...
                "Jqp", Jqp, ...
                "cvec", cvec, ...
                "W", W, ...
                "xHist", xHist, ...
                "uHist", uHist, ...
                "yHist", yHist, ...
                "t", t);
    
        otherwise
            error("Unknown runMode: %s", runMode);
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
