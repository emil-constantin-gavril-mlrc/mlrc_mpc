clear all; clc;

% Include all helper function files
addpath(genpath(fullfile(pwd, 'helpers')))

% Simulation definitions (sampling time, sim time, initial state)
horizon = 3;

%% INIT FOR LAB
Ts_lab = 0.02;
sim_T_lab = 2;

x0_ref_null_lab = [2; 100]; % - ref 0 (these should be coded into the JSON files)
x0_ref_100_lab = [0; 0];   %  - ref 100 (these should be coded into the JSON files)

cfg_file_lab = './laboratory/laboratory_ss.json';
cfg_file_lab_io = './laboratory/laboratory_io.json';

%% INIT FOR PROJ
Ts_proj = 0.01;
sim_T_prj = 30;

x0_ref_null_proj = [0; 10; 0]; % - ref 0 (these should be coded into the JSON files)
x0_ref_100_proj = [0; 10; 0];   %  - ref 100 (these should be coded into the JSON files)

cfg_file_proj = './project/project_ss.json';
cfg_file_proj_io = './project/project_io.json';

%% RUN OPEN LOOP - TEST NOT WORKING
%result_u_0 = runOpenLoop(Ts, sim_T_prj, x0_ref_100, cfg_file_proj,
%"coded");  % RUNOPENLOOP DOESN T WORK



%% --------------------------------------------------------------------- %
%                             FOR LABORATORY                             %
% --------------------------------------------------------------------- %%
% %% RUN MPC - UNCONSTRAINED - REF 0
% result_u_0 = runMPCStudy(Ts_lab, sim_T_lab, x0_ref_null_lab, cfg_file_lab, "unconstrained", "coded", horizon);
% 
% %% RUN MPC - UNCONSTRAINED - REF SET
% result_u_c = runMPCStudy(Ts_lab, sim_T_lab, x0_ref_100_lab, cfg_file_lab, "unconstrained", "coded", horizon);
% 
% %% RUN MPC - CONSTRAINED - REF 0
% result_c_0 = runMPCStudy(Ts_lab, sim_T_lab, x0_ref_null_lab, cfg_file_lab, "constrained", "zero", horizon);
% 
% %% RUN MPC - CONSTRAINED - REF SET
% result_c_c = runMPCStudy(Ts_lab, sim_T_lab, x0_ref_100_lab, cfg_file_lab, "constrained", "coded", horizon);


%% RUN MPC - IO (input-output model, RST form, unconstrained)
% result_io_lab = runMPCStudyIO(Ts_lab, sim_T_lab, cfg_file_lab_io, "coded", horizon);



%% --------------------------------------------------------------------- %
%                             FOR PROJECT                                %
% --------------------------------------------------------------------- %%
%% RUN MPC - UNCONSTRAINED - REF 0
result_u_0 = runMPCStudy(Ts_proj, sim_T_prj, x0_ref_null_proj, cfg_file_proj, "unconstrained", "zero", horizon);

%% RUN MPC - UNCONSTRAINED - REF SET
result_u_c = runMPCStudy(Ts_proj, sim_T_prj, x0_ref_null_proj, cfg_file_proj, "unconstrained", "coded", horizon);

%% RUN MPC - CONSTRAINED - REF 0
result_c_0 = runMPCStudy(Ts_proj, sim_T_prj, x0_ref_null_proj, cfg_file_proj, "constrained", "zero", horizon);

%% RUN MPC - CONSTRAINED - REF SET
result_c_c = runMPCStudy(Ts_proj, sim_T_prj, x0_ref_null_proj, cfg_file_proj, "constrained", "coded", horizon);


%% RUN MPC - IO (input-output model, RST form, unconstrained)
% result_io_proj = runMPCStudyIO(Ts_proj, sim_T_prj, cfg_file_proj_io, "coded", horizon);


% [Pold, Qold, Rold] = tunePQRWeightsFromJson_old(cfg_file_proj, Ts_proj, sim_T_prj, x0_ref_100_proj, "coded", horizon);
% 
% [P, Q, R, wBest] = tunePQRWeightsFromJson( ...
%     cfg_file_proj, Ts_proj, sim_T_prj, x0_ref_100_proj, "coded", horizon, true);