%RUN_ALL  Runs the two report verification harnesses and logs everything.
ROOT = 'C:\Users\emilg\OneDrive\Pictures\ONEDRIVE_BACKUP\MLRC\MCP';
REP  = fullfile(ROOT, '_scratch', 'report');
addpath(REP);
addpath(genpath(fullfile(ROOT, 'src', 'helpers')));
diary(fullfile(REP, 'log.txt'));
diary on;
fprintf('MATLAB run started %s\n', char(datetime('now')));
fprintf('MATLAB version: %s\n', version);

names = {'mx_report_experiments', 'mx_io_mpc_demo'};

% --- static lint pass (mlint): catches syntax errors and dubious code before running
fprintf('\n########## LINT (checkcode) ##########\n');
for i = 1:numel(names)
    f = fullfile(REP, [names{i} '.m']);
    try
        msgs = checkcode(f);
        fprintf('%s : %d message(s)\n', names{i}, numel(msgs));
        for k = 1:numel(msgs)
            m = msgs(k);
            ln = 0;
            if isfield(m, 'line1'); ln = m.line1; elseif isfield(m, 'line'); ln = m.line; end
            tg = '';  if isfield(m, 'tag'); tg = m.tag; end
            mg = '';  if isfield(m, 'message'); mg = m.message; end
            fprintf('   L%-4d %-18s %s\n', ln, tg, mg);
        end
    catch e2
        fprintf('   checkcode failed: %s\n', e2.message);
    end
end

for i = 1:numel(names)
    fprintf('\n\n########## %s ##########\n', names{i});
    try
        feval(names{i});
    catch e
        fprintf('!! %s FAILED: %s\n', names{i}, e.message);
        if ~isempty(e.stack)
            for k = 1:numel(e.stack)
                fprintf('   at %s (line %d)\n', e.stack(k).name, e.stack(k).line);
            end
        end
    end
end

% --- what ended up on disk (figures cannot be inspected visually in this pipeline)
fdir = fullfile(REP, 'figs');
df = dir(fullfile(fdir, '*.png'));
fprintf('\n########## FIGURES in _scratch/report/figs : %d ##########\n', numel(df));
for k = 1:numel(df)
    fprintf('   %-46s %8d bytes\n', df(k).name, df(k).bytes);
end

fprintf('\nrun_all finished %s\n', char(datetime('now')));
diary off;
