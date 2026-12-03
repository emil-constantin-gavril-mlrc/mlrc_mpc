function [xHist, uHist, yHist, t] = simulateAndPlotMPC_QP( ...
    Ad, Bd, C, G, F, Jqp, cvec, W, x0, refSchedule, xInfSchedule, uInfSchedule, sim_T, Ts)
%SIMULATEANDPLOTMPC_QP Simulate constrained MPC closed-loop response using quadprog.
    
    nSteps = round(sim_T / Ts);
    t = 0:Ts:sim_T;
    
    nStates = numel(x0);
    nOutputs = size(C, 1);
    
    xHist = zeros(nStates, nSteps + 1);
    uHist = zeros(1, nSteps);
    yHist = zeros(nOutputs, nSteps + 1);

    uOptHist = zeros(1, nSteps);

    refHist = buildReferenceHistory(refSchedule, sim_T, Ts, nOutputs);


    
    xHist(:, 1) = x0(:);
    yHist(:, 1) = C * xHist(:, 1);
    
    if nargin < 10 || isempty(refSchedule)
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
    
    options = optimoptions('quadprog', 'Display', 'off');
    
    for k = 1:nSteps
        refIdx = find(refSteps <= (k - 1), 1, 'last');
        if isempty(refIdx)
            refIdx = 1;
        end
    
        x_inf = xInfSchedule{refIdx};
        u_inf = uInfSchedule{refIdx};
    
        x = xHist(:, k);
    
        U_inf = repmat(u_inf(:), size(G, 1) / numel(u_inf), 1);
        
        [Uopt, ~, exitflag] = quadprog( ...
            G, F*x - F*x_inf - G*U_inf, ...
            Jqp, cvec + W*x, ...
            [], [], [], [], [], options);
    
        if exitflag <= 0 || isempty(Uopt)
            warning('QP solver failed at step %d (exitflag: %d). Using zero correction.', k, exitflag);
            Uopt = zeros(size(G, 1), 1);
        end
    
        u = Uopt(1);
    
        uHist(k) = u;
        uOptHist(k) = Uopt(1);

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
            title('Constrained MPC Closed-Loop Response with Time-Varying Reference');
        end
    end
    
    subplot(totalSubplots, 1, totalSubplots);
    h1 = stairs(t(1:end-1), uHist, 'LineWidth', 1.5, 'DisplayName', 'u');
    hold on
    h2 = stairs(t(1:end-1), uOptHist, 'g:', 'LineWidth', 1.5,  'DisplayName', 'uOpt');
    hold off

    h1.Color = [0 0.45 0.74];   % blue
    h2.Color = [0.85 0.33 0.10]; % orange
    grid on;
    xlabel('Time (s)');
    ylabel('u (Voltage)');
    legend('show', 'Location', 'best');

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
