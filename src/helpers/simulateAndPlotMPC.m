function [xHist, uHist, yHist, t] = simulateAndPlotMPC( ...
    Ad, Bd, C, KMPC, x0, refSchedule, xInfSchedule, uInfSchedule, sim_T, Ts)
%SIMULATEANDPLOTMPC Simulate closed-loop MPC response with time-varying references.
%
% Inputs:
%   Ad, Bd, C   - Discrete-time state-space matrices
%   KMPC        - Precomputed gain for computing of control horizon (U* = KMPC * xn)
%   x0          - Initial state vector
%   sim_T, Ts   - Total simulation time and sampling time   

    nSteps = round(sim_T / Ts);
    t = 0:Ts:sim_T;
    
    nStates = numel(x0);
    nOutputs = size(C, 1);
    
    xHist = zeros(nStates, nSteps + 1);
    uHist = zeros(1, nSteps);
    yHist = zeros(nOutputs, nSteps + 1);
    
    xHist(:, 1) = x0(:);
    yHist(:, 1) = C * xHist(:, 1);
    
    refHist = buildReferenceHistory(refSchedule, sim_T, Ts, nOutputs);


    if nargin < 6 || isempty(refSchedule)
        refSchedule = struct('sampleStep', 0);
        xInfSchedule = {zeros(nStates, 1)};
        uInfSchedule = {0};
    end
    
    if ~iscell(xInfSchedule)
        xInfSchedule = {xInfSchedule};
    end
    
    if ~iscell(uInfSchedule)
        uInfSchedule = {uInfSchedule};
    end
    
    if numel(xInfSchedule) ~= numel(uInfSchedule)
        error('xInfSchedule and uInfSchedule must have the same number of entries.');
    end
    
    refSteps = zeros(numel(refSchedule), 1);
    for i = 1:numel(refSchedule)
        if isfield(refSchedule, 'sampleStep')
            refSteps(i) = refSchedule(i).sampleStep;
        elseif isfield(refSchedule, 'time')
            refSteps(i) = round(refSchedule(i).time / Ts);
        else
            error('refSchedule must contain sampleStep or time.');
        end
    end
    
    for k = 1:nSteps
        refIdx = find(refSteps <= (k - 1), 1, 'last');
        if isempty(refIdx)
            refIdx = 1;
        end
    
        x_inf = xInfSchedule{refIdx};
        u_inf = uInfSchedule{refIdx};
    
        x = xHist(:, k);
    
        uPred = u_inf + KMPC * (x - x_inf);
        u = uPred(1);
    
        uHist(k) = u;
        xNext = Ad * x + Bd * u;
        xHist(:, k + 1) = xNext;
        yHist(:, k + 1) = C * xNext;
    end
    
    figure;
    stateIdx = find(any(C ~= 0, 1));
    if isempty(stateIdx)
        stateIdx = 1:nStates;
    end
    
    totalSubplots = numel(stateIdx) + 1;
    
    for i = 1:numel(stateIdx)
        subplot(totalSubplots, 1, i);
        plot(t, xHist(stateIdx(i), :), 'LineWidth', 1.5);
        hold on
        plot(t, refHist(min(i, size(refHist, 1)), :), 'r:', 'LineWidth', 1.5);
        hold off
        grid on;
        ylabel(sprintf('x_%d', stateIdx(i)));
        legend('state', 'reference', 'Location', 'best');
        if i == 1
            title('MPC Closed-Loop Response with Time-Varying Reference');
        end
    end
    
    subplot(totalSubplots, 1, totalSubplots);
    stairs(t(1:end-1), uHist, 'LineWidth', 1.5);
    grid on;
    xlabel('Time (s)');
    ylabel('u (Voltage)');
end


function refHist = buildReferenceHistory(refSchedule, sim_T, Ts, nOutputs)
nSteps = round(sim_T / Ts);
refHist = zeros(nOutputs, nSteps + 1);

if isempty(refSchedule)
    return;
end

refSteps = zeros(numel(refSchedule), 1);
for i = 1:numel(refSchedule)
    if isfield(refSchedule, 'sampleStep')
        refSteps(i) = refSchedule(i).sampleStep;
    else
        refSteps(i) = round(refSchedule(i).time / Ts);
    end
end

refValues = vertcat(refSchedule.value);

for k = 1:nSteps + 1
    step = k - 1;
    idx = find(refSteps <= step, 1, 'last');
    if isempty(idx)
        idx = 1;
    end
    refHist(:, k) = refValues(idx, :).';
end
end