function M = resolveJsonSSModel(raw, params, Ts)
if nargin < 2 || isempty(params)
    params = struct();
end

if nargin < 3
    Ts = [];
end

if isnumeric(raw)
    if ~isempty(Ts)
        M = buildReferenceSchedule(raw, Ts);
    else
        M = raw;
    end
    return;
end

if ischar(raw) || (isstring(raw) && isscalar(raw))
    M = evalExprWithParams(raw, params);
    return;
end

if isstring(raw)
    raw = cellstr(raw);
end

if iscell(raw)
    % Case 1: matrix encoded as rows, e.g. { {'a','b'}, {'c','d'} }
    if ~isempty(raw) && all(cellfun(@iscell, raw))
        rowBlocks = cell(size(raw));
        for i = 1:numel(raw)
            rowBlocks{i} = resolveJsonSSModel(raw{i}, params);

            if isnumeric(rowBlocks{i})
                rowBlocks{i} = rowBlocks{i}(:).';
            else
                error('Each JSON row must resolve to a numeric row vector.');
            end
        end

        M = vertcat(rowBlocks{:});

        if ~isempty(Ts)
            M = buildReferenceSchedule(M, Ts);
        end
        return;
    end

    % Case 2: plain cell array of scalar entries
    parts = cell(size(raw));
    for k = 1:numel(raw)
        parts{k} = resolveJsonSSModel(raw{k}, params);
    end

    if all(cellfun(@(x) isnumeric(x) && isscalar(x), parts))
        M = reshape(cell2mat(parts), size(raw));
        return;
    end

    error('Each JSON entry must resolve to a numeric scalar or a numeric row.');
end

error('Unsupported JSON type for state-space entry.');
end

function schedule = buildReferenceSchedule(raw, Ts)
if ~isnumeric(raw) || size(raw, 2) < 2
    error('Reference schedule must be numeric with at least two columns: [time, ref].');
end

if ~(isscalar(Ts) && isnumeric(Ts) && isfinite(Ts) && Ts > 0)
    error('Ts must be a positive finite scalar.');
end

time = raw(:, 1);
value = raw(:, 2:end);

if any(diff(time) < 0)
    error('Reference times must be nondecreasing.');
end

schedule = struct( ...
    'time', num2cell(time), ...
    'sampleStep', num2cell(round(time ./ Ts)), ...
    'value', mat2cell(value, ones(size(value, 1), 1), size(value, 2)));
end

function val = evalExprWithParams(expr, params)
expr = char(string(expr));
names = fieldnames(params);

for k = 1:numel(names)
    pat = ['(?<![A-Za-z0-9_])' regexptranslate('escape', names{k}) '(?![A-Za-z0-9_])'];
    expr = regexprep(expr, pat, sprintf('(%g)', params.(names{k})));
end

val = eval(expr);
end
