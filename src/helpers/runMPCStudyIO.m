function results = runMPCStudyIO(Ts, sim_T, jsonFile, referenceMode, hp, lambda)
%RUNMPCSTUDYIO Predictive control based on the input-output model
% (Laboratory_IO). Unconstrained, analytical solution (slides 18-19).
%
% results = runMPCStudyIO(Ts, sim_T, jsonFile, referenceMode, hp, lambda)
%   hp, lambda - optional, default values are read from the JSON file

    if nargin < 1 || isempty(Ts)
        Ts = 0.02;
    end
    if nargin < 2 || isempty(sim_T)
        sim_T = 2;
    end
    if nargin < 3 || isempty(jsonFile)
        jsonFile = "./laboratory/laboratory_io.json";
    end
    if nargin < 4 || isempty(referenceMode)
        referenceMode = "coded";
    end

    cfg  = jsondecode(fileread(char(jsonFile)));
    phys = cfg.physical;

    if nargin < 5 || isempty(hp)
        hp = cfg.ioMPC.hp;
    end
    if nargin < 6 || isempty(lambda)
        lambda = cfg.ioMPC.lambda;
    end

    %% Process model: continuous TF -> discrete TF (ZOH)
    num = resolveJsonSSModel(cfg.transferFunction.num, phys);
    den = resolveJsonSSModel(cfg.transferFunction.den, phys);

    tfc = tf(num(:).', den(:).');
    tfd = c2d(tfc, Ts, 'zoh');
    [numd, dend] = tfdata(tfd, 'v');

    % A(z^-1) monic, z^(-d-1) B(z^-1)
    numd = numd / dend(1);
    A    = dend / dend(1);
    first = find(abs(numd) > 1e-12, 1, 'first');
    d = first - 2;                          % numd(1) <-> z^0, so z^-(first-1) = z^(-d-1)
    B = numd(first:end);

    % Disturbance model polynomials
    C = cfg.ioMPC.C(:).';
    D = cfg.ioMPC.D(:).';

    %% Horizons (Laboratory_theme, slide 6)
    hi = d + 1;                             % minimum prediction horizon
    hc = hp - d;                            % control horizon

    %% Diophantine equations + prediction matrix
    dio = solveDiophantineIO(A, B, C, D, d, hi, hp, hc);

    %% Control law, RST form
    [R, S, T, gam] = computeRST_IO(dio, C, d, hi, hp, hc, lambda);

    fprintf('\n--- I/O MPC (Ts = %g s, d = %d, hi = %d, hp = %d, hc = %d, lambda = %g) ---\n', ...
        Ts, d, hi, hp, hc, lambda);
    disp('A ='); disp(A);
    disp('B ='); disp(B);
    disp('E ='); disp(dio.E);
    disp('F ='); disp(dio.F);
    disp('G ='); disp(dio.G);
    disp('H ='); disp(dio.H);
    disp('R ='); disp(R);
    disp('S ='); disp(S);
    disp('T ='); disp(T);
    % D = 1 - z^-1  =>  zero steady-state error if S(1) = T(1)
    fprintf('S(1) = %.4f, T(1) = %.4f\n', sum(S), sum(T));

    %% Reference schedule
    switch lower(string(referenceMode))
        case "zero"
            refRaw = cfg.constraints.referencesZero;
        case "coded"
            refRaw = cfg.constraints.referencesCoded;
        otherwise
            error("Unknown referenceMode: %s", referenceMode);
    end
    refSchedule = resolveJsonSSModel(refRaw, phys, Ts);

    %% Closed-loop simulation
    [uHist, yHist, wHist, t] = simulateAndPlotMPC_IO( ...
        A, B, d, R, S, T, D, refSchedule, sim_T, Ts);

    results = struct();
    results.cfg = cfg;
    results.tfc = tfc;
    results.tfd = tfd;
    results.A = A;  results.B = B;  results.C = C;  results.D = D;
    results.d = d;  results.hi = hi; results.hp = hp; results.hc = hc;
    results.lambda = lambda;
    results.E = dio.E;  results.F = dio.F;  results.G = dio.G;  results.H = dio.H;
    results.gamma = gam;
    results.R = R;  results.S = S;  results.T = T;
    results.uHist = uHist;
    results.yHist = yHist;
    results.wHist = wHist;
    results.t = t;
end
