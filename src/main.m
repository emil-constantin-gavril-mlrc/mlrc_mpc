clear all; clc; close all;

% Include all helper function files
addpath(genpath(fullfile(pwd, 'libraries')))

%% --------------------------------------------------------------------- %
%                               SETTINGS                                 %
% --------------------------------------------------------------------- %%
% LABORATORY
lab.Ts        = 0.02;
lab.sim_T     = 2;
lab.horizonSS = 3;                              % SS-MPC prediction horizon
lab.x0_ref0   = [2; 100];                       % initial state, ref 0 scenario
lab.x0_refSet = [0; 0];                         % initial state, ref set scenario
lab.cfgSS     = './laboratory/laboratory_ss.json';
lab.cfgIO     = './laboratory/laboratory_io.json';   % hp, lambda read from JSON

% PROJECT
proj.Ts        = 0.01;
proj.sim_T     = 30;
proj.horizonSS = 10;                            % SS-MPC prediction horizon
proj.x0_ref0   = [0; 10; 0];
proj.x0_refSet = [0; 10; 0];
proj.cfgSS     = './project/project_ss.json';
proj.cfgIO     = './project/project_io.json';       % hp, lambda read from JSON

%% --------------------------------------------------------------------- %
%                                 MENUS                                  %
% --------------------------------------------------------------------- %%
% 1) Laboratory or project
studyChoice = menu('Select the study', 'Laboratory', 'Project');
switch studyChoice
    case 1
        cfg = lab;   studyName = 'Laboratory';
    case 2
        cfg = proj;  studyName = 'Project';
    otherwise
        disp('No study selected. Exiting.'); return;
end

% 2) State-space or input-output model
modelChoice = menu(sprintf('%s - select the model', studyName), ...
                   'SS (state-space MPC)', 'IO (input-output MPC)');

switch modelChoice
    case 1  %% ------------------------- SS -------------------------- %%
        % 3) Scenario
        scenarioChoice = menu(sprintf('%s - SS scenario', studyName), ...
            'Unconstrained - ref 0', ...
            'Unconstrained - ref set', ...
            'Constrained - ref 0', ...
            'Constrained - ref set', ...
            'All 4 scenarios');

        %               constraint mode   reference  initial state
        scenarios = { "unconstrained",  "zero",    cfg.x0_ref0;
                      "unconstrained",  "coded",   cfg.x0_refSet;
                      "constrained",    "zero",    cfg.x0_ref0;
                      "constrained",    "coded",   cfg.x0_refSet };

        if scenarioChoice == 0
            disp('No scenario selected. Exiting.'); return;
        elseif scenarioChoice == 5
            toRun = 1:4;
        else
            toRun = scenarioChoice;
        end

        results = cell(1, numel(toRun));
        for k = 1:numel(toRun)
            s = toRun(k);
            fprintf('\n=== %s | SS | %s | ref %s ===\n', ...
                studyName, scenarios{s, 1}, scenarios{s, 2});
            results{k} = runMPCStudy(cfg.Ts, cfg.sim_T, scenarios{s, 3}, ...
                cfg.cfgSS, scenarios{s, 1}, scenarios{s, 2}, cfg.horizonSS);
        end

    case 2  %% ------------------------- IO -------------------------- %%
        % Unconstrained I/O MPC (RST form); hp and lambda come from the JSON
        fprintf('\n=== %s | IO ===\n', studyName);
        result_io = runMPCStudyIO(cfg.Ts, cfg.sim_T, cfg.cfgIO, "coded");

    otherwise
        disp('No model selected. Exiting.'); return;
end

% [P, Q, R] = tuneMpcWeightsFromJson(proj.cfgSS, proj.Ts, proj.sim_T, proj.x0_refSet, "coded", proj.horizonSS);
