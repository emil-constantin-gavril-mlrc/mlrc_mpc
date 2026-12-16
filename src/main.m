clear all; clc; close all;

% Include all helper function files
addpath(genpath(fullfile(pwd, 'helpers')))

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
lab.cfgSSold  = '';                             % no "original tuning" variant
lab.Nold      = [];

% PROJECT
proj.Ts        = 0.01;
proj.sim_T     = 30;
proj.horizonSS = 100;                            % SS-MPC prediction horizon
proj.x0_ref0   = [0; 10; 0];
proj.x0_refSet = [0; 10; 0];
proj.cfgSS     = './project/project_ss.json';
proj.cfgIO     = './project/project_io.json';       % hp, lambda read from JSON
proj.cfgSSold  = './project/project_ss_old.json';   % theta-only weights, before re-tuning
proj.Nold      = 10;                               % horizon used with those weights

%% --------------------------------------------------------------------- %
%                                 MENUS                                  %
% --------------------------------------------------------------------- %%
% Every dataset shown in MPC_SS_vs_IO_presentation.pptx is reachable here.
%
%   State-space MPC - 4 implementations: {unconstrained, constrained (QP)}
%                                          x {ref 0, ref set (coded)}
%   Input-output MPC (GPC / RST) - one control law, run two ways:
%       without actuator limits          -> the raw predictive law
%       with limits inside the recursion -> "GPC + clipping"
%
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

% 2) One entry per dataset of this study
%            runMode          reference   initial state   config file      N       deck curve
ssRows = { "unconstrained",  "zero",     cfg.x0_ref0,   cfg.cfgSS,   cfg.horizonSS, 'ref 0 (not plotted in the deck)';
           "unconstrained",  "coded",    cfg.x0_refSet, cfg.cfgSS,   cfg.horizonSS, 'SS-MPC';
           "constrained",    "zero",     cfg.x0_ref0,   cfg.cfgSS,   cfg.horizonSS, 'ref 0 (not plotted in the deck)';
           "constrained",    "coded",    cfg.x0_refSet, cfg.cfgSS,   cfg.horizonSS, 'SS-MPC + QP' };
ioRows = { false, 'GPC (no actuator limits)';
           true,  'GPC + clipping (limits applied in the loop)' };

ssLabels = { 'SS-MPC unconstrained   - ref 0', ...
             'SS-MPC unconstrained   - ref set', ...
             'SS-MPC + QP constrained - ref 0', ...
             'SS-MPC + QP constrained - ref set' };
ioLabels = { 'I/O MPC (GPC) - NO actuator limits', ...
             'I/O MPC (GPC) - limits applied in the loop' };
labels   = [ssLabels, ioLabels];

if ~isempty(cfg.cfgSSold)
    oldRow   = { "unconstrained", "coded", cfg.x0_refSet, cfg.cfgSSold, cfg.Nold, 'Original tuning' };
    labels   = [labels, { sprintf('SS-MPC unconstrained - original tuning, N = %d', cfg.Nold) }];
else
    oldRow   = {};
end
labels = [labels, { 'ALL datasets of this study (one run each)' }];

datasetChoice = menu(sprintf('%s - select the dataset', studyName), labels{:});
if datasetChoice == 0
    disp('No dataset selected. Exiting.'); return;
elseif datasetChoice == numel(labels)
    toRun = 1:(numel(labels) - 1);
else
    toRun = datasetChoice;
end

results = cell(1, numel(toRun));
for k = 1:numel(toRun)
    s = toRun(k);

    if s <= numel(ssLabels)
        %% ---------------- state-space MPC ----------------
        r = ssRows(s, :);
        fprintf('\n=== %s | SS | %s | ref %s | N = %d | %s ===\n', ...
            studyName, string(r{1}), string(r{2}), r{5}, string(r{6}));
        results{k} = runMPCStudy(cfg.Ts, cfg.sim_T, r{3}, r{4}, ...
            r{1}, r{2}, r{5});

    elseif s <= numel(ssLabels) + numel(ioRows)
        %% ---------------- input-output MPC (GPC / RST) ----------------
        r = ioRows(s - numel(ssLabels), :);
        fprintf('\n=== %s | IO | hp/lambda from JSON | %s | %s ===\n', ...
            studyName, mat2str(r{1}), string(r{2}));
        results{k} = runMPCStudyIO(cfg.Ts, cfg.sim_T, cfg.cfgIO, "coded", ...
            [], [], r{1});

    else
        %% ---------------- project, weights before re-tuning ----------------
        r = oldRow;
        fprintf('\n=== %s | SS | %s | ref %s | N = %d | %s | %s ===\n', ...
            studyName, string(r{1}), string(r{2}), r{5}, string(r{6}), string(r{4}));
        results{k} = runMPCStudy(cfg.Ts, cfg.sim_T, r{3}, r{4}, ...
            r{1}, r{2}, r{5});
    end

end

% [P, Q, R] = tunePQRWeightsFromJson(proj.cfgSS, proj.Ts, proj.sim_T, proj.x0_refSet, "coded", proj.horizonSS);
