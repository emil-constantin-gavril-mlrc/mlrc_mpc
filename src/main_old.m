clear all; clc;

% Simulation definitions (sampling time, sim time, initial state)
Ts = 0.02;
sim_T = 2;
x0_ref_null = [2; 100]; % - ref 0
x0_ref_100 = [0; 0];   %  - ref 100

%% State-Space dependencies import (json)
%%%%%%%%%%%%%%%%%%%%%%%% MADE WITH GEMINI %%%%%%%%%%%%%%%%%%%%
% vvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvv %

cfg = jsondecode(fileread('./laboratory/laboratory_ss.json'));

% Export state system matrices
p = cfg.physical;
A = resolveJsonSSModel(cfg.stateSpace.A, p);
B = resolveJsonSSModel(cfg.stateSpace.B, p);
C = resolveJsonSSModel(cfg.stateSpace.C, p);
D = resolveJsonSSModel(cfg.stateSpace.D, p);

% ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ %
%%%%%%%%%%%%%%%%%%%%%%%% MADE WITH GEMINI %%%%%%%%%%%%%%%%%%%%

%% State-Space definition for
% CT (Continous time)
ssc = ss(A,B,C,D);
[tfc_num, tfc_den] = ss2tf(ssc.A, ssc.B, ssc.C, ssc.D);
% DT (Discrete time)
ssd = c2d(ssc,Ts);
[tfd_num, tfd_den] = ss2tf(ssd.A,ssd.B,ssd.C,ssd.D);

%% MCP controller compute in DT (output = KMPC)
% Define prediction horizon
N = 3;

% Compute prediction matrices
Ad = ssd.A;
Bd = ssd.B;
Cd = ssd.C;
zeros_B = zeros(size(Bd));


%% MPC Constraint Construction in DT
m = size(Bd, 2);
p = size(Cd, 1);
n = size(Ad, 1);




% Time-varying reference schedule: [time, ref] or [time, r1, r2, ...]
ref0Schedule   = resolveJsonSSModel(cfg.constraints.referencesZero, cfg.physical, Ts);
refCodeSchedule = resolveJsonSSModel(cfg.constraints.referencesCoded, cfg.physical, Ts);

% Precompute steady-state targets for each reference entry
[xInf0, uInf0] = solveReferenceSchedule(Ad, Bd, Cd, ref0Schedule);
[xInfCode, uInfCode] = solveReferenceSchedule(Ad, Bd, Cd, refCodeSchedule);








% Define P, Q, R penalization matrices
P = cfg.penalMatrices.P;
Q = cfg.penalMatrices.Q;
R = cfg.penalMatrices.R;

phi = [];
gamma = [Bd];
for i=1:N
    phi = [phi; Ad^i];
    for j = 1:i
        gamma((i-1)*size(Ad,1)+1:i*size(Ad,1), ...
            (j-1)*size(Bd,2)+1:j*size(Bd,2)) = Ad^(i-j)*Bd;
    end
end

% Compute cost function matrices
zeros_P = zeros(size(P));
zeros_Q = zeros_P;
omega = [];
psi = [];
for i=1:(N-1)
    omega = blkdiag(omega, Q);
    psi = blkdiag(psi, R);
end
omega = blkdiag(omega, P);
psi = blkdiag(psi, R);

G = 2*(psi+gamma'*omega*gamma);
F = 2 * gamma' * omega * phi;
KMPC = -inv(G)*F; 

%% Simulation and plotting (with refference)

% Unconstrained, no reference
[xHist0, uHist0, yHist0, t] = simulateAndPlotMPC( ...
    Ad, Bd, C, KMPC, x0_ref_null, ref0Schedule, xInf0, uInf0, sim_T, Ts);

% Unconstrained, coded reference
[xHist1, uHist1, yHist1, t] = simulateAndPlotMPC( ...
    Ad, Bd, C, KMPC, x0_ref_100, refCodeSchedule, xInfCode, uInfCode, sim_T, Ts);

%% MPC constraint import
% Bounds loaded from JSON in main.m
% umin, umax, ymin, ymax
u_min  = cfg.constraints.u_min;     % Scalar
u_max  = cfg.constraints.u_max;     % Scalar
y_min  = cfg.constraints.y_min;     % Scalar
y_max  = cfg.constraints.y_max;     % Scalar

% Define single-step matrices (Lab Page 18-19)
M0 = [zeros(m, n); zeros(m, n); -Cd; Cd]; 
E0 = [-eye(m); eye(m); zeros(2*p, m)];
b0 = [-u_min; u_max; -y_min; y_max];

% Simulate extended constraint matrices for different constraints at each
% horizon step
M = cell(N+1,1);
for k = 1:N+1
    M{k} = M0;  % M{i} == M{i+1}, for i = 1:N
end

E = cell(N+1,1);
for k = 1:N
    E{k} = E0;  % E{i} == E{i+1}, for i = 1:N-1
end

b = cell(N+1,1);
for k = 1:N+1
    b{k} = b0;  % b{i} == b{i+1}, for i = 1:N-1
end

% Delta
rM = size(M{1},1);
cM = size(M{1},2);

Delta = [M{1};
    zeros(N*rM, cM)];

% Upsilon
Upsilon = [];
paddUps = zeros(size(M{1}, 1), size(M{1}, 2)*N); % Top padding
for k = 2:N+1
    % Starting with M{2} (in lab it's M{1} for 0 based indexing)
    Upsilon = blkdiag(Upsilon, M{k}); 
end
Upsilon = [paddUps; Upsilon];

% Epsilon
Epsilon = []; % Starting with E{1} (in lab it's E{0} for 0 based indexing)
paddEps = zeros(size(E{1}, 1), size(E{1}, 2)*N); % Bottom padding
for k = 1:N
    Epsilon = blkdiag(Epsilon, E{k});
end
Epsilon = [Epsilon; paddEps];


% --- 4. Construct cvec ---
% cvec needs to match the row count, including zero padding for the terminal input slots
cvec = cell2mat(b);

% --- 5. Compute Final Constraint Matrices for quadprog ---
Jqp = Upsilon * gamma + Epsilon;
W   = -Delta - Upsilon * phi;

%% Simulation and plotting (with refference + constraints)
%%%%%%%%%%%%%%%%%%%%%%%% MADE WITH GEMINI %%%%%%%%%%%%%%%%%%%%
% vvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvv %

% Constrained, no reference
simulateAndPlotMPC_QP( ...
    Ad, Bd, C, G, F, Jqp, cvec, W, x0_ref_null, ref0Schedule, xInf0, uInf0, sim_T, Ts);

% Constrained, coded reference
simulateAndPlotMPC_QP( ...
    Ad, Bd, C, G, F, Jqp, cvec, W, x0_ref_100, refCodeSchedule, xInfCode, uInfCode, sim_T, Ts);

% ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ %
%%%%%%%%%%%%%%%%%%%%%%%% MADE WITH GEMINI %%%%%%%%%%%%%%%%%%%%
