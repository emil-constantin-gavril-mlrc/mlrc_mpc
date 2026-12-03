root = fileparts(pwd);
addpath(fullfile(root, 'src', 'helpers'));

jsonFile = fullfile(root, 'src', 'project', 'project_ss.json');
cfg = jsondecode(fileread(jsonFile));

qInit = abs(diag(cfg.penalMatrices.Q));
pInit = abs(diag(cfg.penalMatrices.P));
rInit = abs(cfg.penalMatrices.R(:));
w0 = log10([qInit; pInit; rInit]);

fprintf('qInit =\n'); disp(qInit);
fprintf('pInit =\n'); disp(pInit);
fprintf('rInit =\n'); disp(rInit);
fprintf('w0 = log10([qInit; pInit; rInit]) =\n'); disp(w0);
fprintf('finite w0: %d/%d\n', nnz(isfinite(w0)), numel(w0));

warningState = warning('off', 'all');
[P, Q, R, wBest] = tuneMpcWeightsFromJson( ...
    jsonFile, 0.01, 1.0, [0; 10; 0], "coded", 3);
warning(warningState);

fprintf('finite wBest: %d/%d\n', nnz(isfinite(wBest)), numel(wBest));
fprintf('P =\n'); disp(P);
fprintf('Q =\n'); disp(Q);
fprintf('R =\n'); disp(R);
fprintf('wBest =\n'); disp(wBest);
