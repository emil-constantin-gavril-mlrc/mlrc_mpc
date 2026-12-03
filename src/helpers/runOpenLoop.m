function results = runOpenLoop(Ts, sim_T, x0, jsonFile, referenceMode)
%RUNOPENLOOP Simulate the plant in open loop for one scenario.
% RUNOPENLOOP DOESN T WORK IT SHOULD FOLLOW RUNMPCSTUDY IT DOES NOT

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
    if nargin < 5 || isempty(referenceMode)
        referenceMode = "coded";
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
    Dd = ssd.D;
    
    % Reference schedules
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
        otherwise
            error("Unknown referenceMode: %s", referenceMode);
    end

    uInf = toNumericValue(uInf);
    uInf = uInf(:);


    
    % Open-loop simulation
    nx = size(Ad, 1);
    nu = size(Bd, 2);
    ny = size(Cd, 1);
    nSteps = round(sim_T / Ts);
    
    if numel(uInf) ~= nu
        if numel(uInf) > nu
            uInf = uInf(1:nu);
        else
            error("uInf must have %d elements for this model. Got %d.", nu, numel(uInf));
        end
    end

    xHist = zeros(nx, nSteps + 1);
    uHist = zeros(nu, nSteps);
    yHist = zeros(ny, nSteps);
    t = (0:nSteps) * Ts;
    
    xHist(:, 1) = x0(:);
    
    for k = 1:nSteps
        uHist(:, k) = uInf(:);
        yHist(:, k) = Cd * xHist(:, k) + Dd * uHist(:, k);
        xHist(:, k + 1) = Ad * xHist(:, k) + Bd * uHist(:, k);
    end
    
    figure;
    stairs(t(1:end-1), yHist.');
    grid on;
    xlabel("Time [s]");
    ylabel("Output");
    title("Open-loop output");
    
    results = struct();
    results.cfg = cfg;
    results.ssc = ssc;
    results.ssd = ssd;
    results.Ad = Ad;
    results.Bd = Bd;
    results.Cd = Cd;
    results.Dd = Dd;
    results.refSchedule = refSchedule;
    results.xInf = xInf;
    results.uInf = uInf;
    results.xHist = xHist;
    results.uHist = uHist;
    results.yHist = yHist;
    results.t = t;
    results.referenceMode = string(referenceMode);

end


function x = toNumericValue(x)
if iscell(x)
    if numel(x) == 1
        x = x{1};
    else
        x = cell2mat(x);
    end
end
end
