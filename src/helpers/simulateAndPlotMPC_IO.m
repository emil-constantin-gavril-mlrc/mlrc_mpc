function [uHist, yHist, wHist, t] = simulateAndPlotMPC_IO( ...
    A, B, d, R, S, T, D, refSchedule, sim_T, Ts)
%SIMULATEANDPLOTMPC_IO Closed-loop simulation of the I/O predictive controller
% in the standard RST structure (Laboratory_IO, slides 20-21, Fig. 7).
%
% Process  : A(z^-1) y(t) = z^(-d-1) B(z^-1) u(t)          (e(t) = 0)
% Control  : R(z^-1) D(z^-1) u(t) = T(z^-1) w(t+hp) - S(z^-1) y(t)   eq. (20)
%
% The set-point r(t) from the JSON schedule is applied as w(t+hp).

    A = A(:).'; B = B(:).'; R = R(:).'; S = S(:).'; T = T(:).'; D = D(:).';

    nSteps = round(sim_T / Ts);
    t = (0:nSteps) * Ts;

    wHist = buildReferenceHistory(refSchedule, sim_T, Ts);
    uHist = zeros(1, nSteps + 1);
    yHist = zeros(1, nSteps + 1);

    RD = conv(R, D);                        % R(z^-1) D(z^-1)

    for k = 1:nSteps + 1                    % k = t + 1 (MATLAB indexing)
        % --- process output y(t) ---
        y = 0;
        for i = 1:numel(A) - 1
            y = y - A(i + 1) * past(yHist, k - i);
        end
        for i = 0:numel(B) - 1
            y = y + B(i + 1) * past(uHist, k - d - 1 - i);
        end
        yHist(k) = y;

        % --- control law, eq. (20) ---
        u = 0;
        for i = 1:numel(RD) - 1
            u = u - RD(i + 1) * past(uHist, k - i);
        end
        for i = 0:numel(S) - 1
            u = u - S(i + 1) * past(yHist, k - i);
        end
        for i = 0:numel(T) - 1
            u = u + T(i + 1) * past(wHist, k - i);
        end
        uHist(k) = u / RD(1);
    end

    figure;
    subplot(2, 1, 1);
    stairs(t, uHist, 'b', 'LineWidth', 1.5);
    grid on;
    xlabel('Time [s]');
    ylabel('Armature voltage [V]');
    title('I/O-MPC closed-loop response');

    subplot(2, 1, 2);
    plot(t, wHist, 'k', 'LineWidth', 1.5);
    hold on
    plot(t, yHist, 'r', 'LineWidth', 1.5);
    hold off
    grid on;
    xlabel('Time [s]');
    ylabel('Rotor angular velocity [rad/s]');
    legend('Reference', 'Output', 'Location', 'best');
end

function v = past(x, k)
% signal value at index k, 0 before the simulation start (zero initial conditions)
    if k >= 1
        v = x(k);
    else
        v = 0;
    end
end

function refHist = buildReferenceHistory(refSchedule, sim_T, Ts)
    nSteps = round(sim_T / Ts);
    refHist = zeros(1, nSteps + 1);

    if isempty(refSchedule)
        return;
    end

    refSteps  = [refSchedule.sampleStep];
    refValues = vertcat(refSchedule.value);

    for k = 1:nSteps + 1
        idx = find(refSteps <= (k - 1), 1, 'last');
        if isempty(idx)
            idx = 1;
        end
        refHist(k) = refValues(idx, 1);
    end
end
