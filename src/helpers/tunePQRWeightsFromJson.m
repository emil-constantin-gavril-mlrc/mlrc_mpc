function [P, Q, R, wBest] = tunePQRWeightsFromJson( ...
    jsonFile, Ts, sim_T, x0, referenceMode, N, saveResults)
%TUNEPQRWEIGHTSFROMJSON Tune diagonal MPC weights from closed-loop simulation.
%
% Positive diagonal entries in P and Q are tuned in bounded logarithmic
% coordinates. Diagonal zeros remain fixed at zero. The first positive R
% entry is also fixed to remove the common scaling ambiguity in P, Q, and R.
%
% [P,Q,R,wBest] = tunePQRWeightsFromJson(jsonFile, Ts, sim_T, x0, ...
%     referenceMode, N, saveResults)
%
% Set saveResults to true to replace penalMatrices in the JSON file.

    if nargin < 2 || isempty(Ts)
        Ts = 0.02;
    end
    if nargin < 3 || isempty(sim_T)
        sim_T = 2;
    end
    if nargin < 4 || isempty(x0)
        x0 = [2; 100];
    end
    if nargin < 5 || isempty(referenceMode)
        referenceMode = "coded";
    end
    if nargin < 6 || isempty(N)
        N = 3;
    end
    if nargin < 7 || isempty(saveResults)
        saveResults = false;
    end

    validateattributes(saveResults, {'logical'}, {'scalar'});
    validateattributes(Ts, {'numeric'}, {'real', 'scalar', 'finite', 'positive'});
    validateattributes(sim_T, {'numeric'}, {'real', 'scalar', 'finite', 'positive'});
    validateattributes(N, {'numeric'}, {'real', 'scalar', 'integer', 'positive'});

    cfg = jsondecode(fileread(char(jsonFile)));
    phys = cfg.physical;
    A = resolveJsonSSModel(cfg.stateSpace.A, phys);
    B = resolveJsonSSModel(cfg.stateSpace.B, phys);
    C = resolveJsonSSModel(cfg.stateSpace.C, phys);
    D = resolveStateSpaceD(cfg, C, B, phys);

    discreteModel = c2d(ss(A, B, C, D), Ts);
    Ad = discreteModel.A;
    Bd = discreteModel.B;
    Cd = discreteModel.C;

    nx = size(Ad, 1);
    nu = size(Bd, 2);
    x0 = double(x0(:));
    if numel(x0) ~= nx
        error('x0 must have %d elements to match the state dimension.', nx);
    end

    ref0Schedule = resolveJsonSSModel( ...
        cfg.constraints.referencesZero, phys, Ts);
    refCodeSchedule = resolveJsonSSModel( ...
        cfg.constraints.referencesCoded, phys, Ts);
    switch lower(string(referenceMode))
        case "zero"
            refSchedule = ref0Schedule;
        case "coded"
            refSchedule = refCodeSchedule;
        otherwise
            error("Unknown referenceMode: %s", referenceMode);
    end

    [xInfSchedule, uInfSchedule] = solveReferenceSchedule( ...
        Ad, Bd, Cd, refSchedule);

    [qInit, pInit, rInit] = initialDiagonalWeights(cfg, nx, nu);
    baseWeights = [qInit(:); pInit(:); rInit(:)];
    [tunableMask, fixedRIndex] = prepareWeightSearch(baseWeights, nx, nu);

    fullLogInit = finiteLog10(baseWeights);
    w0 = fullLogInit(tunableMask);

    if isempty(w0)
        wBest = fullLogInit;
        [Q, P, R] = weightsFromLogVector(wBest, baseWeights, nx, nu);
    else
        lowerBounds = w0 - 4;
        upperBounds = w0 + 4;
        objective = @(w) mpcWeightCostFromJson( ...
            w, baseWeights, tunableMask, ...
            Ad, Bd, Cd, x0, refSchedule, ...
            xInfSchedule, uInfSchedule, sim_T, Ts, N);

        options = optimoptions('fmincon', ...
            'Display', 'iter', ...
            'Algorithm', 'sqp', ...
            'MaxFunctionEvaluations', 800, ...
            'MaxIterations', 150, ...
            'FiniteDifferenceStepSize', 1e-3, ...
            'OptimalityTolerance', 1e-7, ...
            'StepTolerance', 1e-8, ...
            'FunctionTolerance', 1e-8);

        [tunedLogs, finalCost, exitFlag, output] = fmincon( ...
            objective, w0, [], [], [], [], ...
            lowerBounds, upperBounds, [], options);

        wBest = fullLogInit;
        wBest(tunableMask) = tunedLogs;
        [Q, P, R] = weightsFromLogVector(wBest, baseWeights, nx, nu);

        fprintf(['\nWeight tuning finished: cost=%g, exitFlag=%d, ' ...
            'iterations=%d, evaluations=%d.\n'], ...
            finalCost, exitFlag, output.iterations, output.funcCount);
        if exitFlag <= 0
            warning(['Weight optimization did not converge to a requested ' ...
                'stopping condition: %s'], output.message);
        end
    end

    validateWeightResults(P, Q, R, fixedRIndex);

    if saveResults
        saveConfigAtomically(jsonFile, P, Q, R);
        fprintf('Saved tuned P, Q, and R to %s\n', char(jsonFile));
    end
end

function D = resolveStateSpaceD(cfg, C, B, phys)
    if isfield(cfg.stateSpace, 'D') && ~isempty(cfg.stateSpace.D)
        D = resolveJsonSSModel(cfg.stateSpace.D, phys);
    else
        D = zeros(size(C, 1), size(B, 2));
    end
end

function [qInit, pInit, rInit] = initialDiagonalWeights(cfg, nx, nu)
    if ~isfield(cfg, 'penalMatrices')
        error('JSON must contain a penalMatrices object.');
    end

    qInit = readInitialDiagonal(cfg.penalMatrices, 'Q', nx, 'Q');
    pInit = readInitialDiagonal(cfg.penalMatrices, 'P', nx, 'P');
    rInit = readInitialDiagonal(cfg.penalMatrices, 'R', nu, 'R');
end

function value = readInitialDiagonal(penalMatrices, field, n, matrixName)
    if ~isfield(penalMatrices, field)
        value = ones(n, 1);
        return;
    end

    raw = double(penalMatrices.(field));
    if numel(raw) == n && isvector(raw)
        value = raw(:);
    elseif isequal(size(raw), [n, n])
        value = diag(raw);
        offDiagonal = raw - diag(diag(raw));
        if any(offDiagonal(:) ~= 0)
            warning('%s is non-diagonal; only its diagonal will be tuned.', ...
                matrixName);
        end
    elseif isscalar(raw) && n == 1
        value = raw;
    else
        error('%s must be a scalar, an %d-vector, or an %dx%d matrix.', ...
            matrixName, n, n, n);
    end

    if any(~isfinite(value)) || any(value < 0)
        error('%s diagonal entries must be finite and nonnegative.', matrixName);
    end
end

function [tunableMask, fixedRIndex] = prepareWeightSearch( ...
    baseWeights, nx, nu)
    rInit = baseWeights(2*nx + (1:nu));
    fixedRIndex = find(rInit > 0, 1, 'first');
    if isempty(fixedRIndex)
        error('At least one R diagonal entry must be strictly positive.');
    end

    tunableMask = baseWeights > 0;
    tunableMask(2*nx + fixedRIndex) = false;
end

function logs = finiteLog10(weights)
    logs = log10(weights);
    logs(~isfinite(logs)) = 0;
end

function J = mpcWeightCostFromJson( ...
    tunedLogs, baseWeights, tunableMask, ...
    Ad, Bd, Cd, x0, refSchedule, xInfSchedule, uInfSchedule, sim_T, Ts, N)

    if any(~isfinite(tunedLogs))
        J = 1e100;
        return;
    end

    nx = size(Ad, 1);
    nu = size(Bd, 2);
    fullLogs = finiteLog10(baseWeights);
    fullLogs(tunableMask) = tunedLogs;
    [Q, P, R] = weightsFromLogVector(fullLogs, baseWeights, nx, nu);

    try
        [~, ~, ~, ~, KMPC] = buildMpcMatrices(Ad, Bd, N, P, Q, R);
    catch
        J = 1e100;
        return;
    end
    if any(~isfinite(KMPC), 'all')
        J = 1e100;
        return;
    end

    [xHist, uHist, yHist] = simulateClosedLoopMPC( ...
        Ad, Bd, Cd, KMPC, x0, refSchedule, ...
        xInfSchedule, uInfSchedule, sim_T, Ts);

    if any(~isfinite(xHist), 'all') || ...
            any(~isfinite(uHist), 'all') || ...
            any(~isfinite(yHist), 'all')
        J = 1e100;
        return;
    end

    refHist = buildReferenceHistory(refSchedule, sim_T, Ts, size(Cd, 1));
    trackingError = yHist - refHist;
    inputChange = diff([uHist(:, 1), uHist], 1, 2);

    J = sum(trackingError(:).^2) + ...
        0.01*sum(uHist(:).^2) + ...
        0.1*sum(inputChange(:).^2);
    if ~isfinite(J)
        J = 1e100;
    end
end

function [Q, P, R] = weightsFromLogVector(fullLogs, baseWeights, nx, nu)
    weights = zeros(size(baseWeights));
    positive = baseWeights > 0;
    weights(positive) = 10.^fullLogs(positive);

    q = weights(1:nx);
    p = weights(nx + (1:nx));
    r = weights(2*nx + (1:nu));

    Q = diag(q);
    P = diag(p);
    if nu == 1
        R = r(1);
    else
        R = diag(r);
    end
end

function [xHist, uHist, yHist] = simulateClosedLoopMPC( ...
    Ad, Bd, Cd, KMPC, x0, refSchedule, ...
    xInfSchedule, uInfSchedule, sim_T, Ts)

    nSteps = round(sim_T / Ts);
    nx = size(Ad, 1);
    nu = size(Bd, 2);
    ny = size(Cd, 1);
    refSteps = [refSchedule.sampleStep];

    xHist = zeros(nx, nSteps + 1);
    uHist = zeros(nu, nSteps);
    yHist = zeros(ny, nSteps + 1);
    xHist(:, 1) = x0(:);
    yHist(:, 1) = Cd*xHist(:, 1);

    for k = 1:nSteps
        refIdx = find(refSteps <= k - 1, 1, 'last');
        if isempty(refIdx)
            refIdx = 1;
        end

        xInf = xInfSchedule{refIdx}(:);
        uInf = uInfSchedule{refIdx}(:);
        x = xHist(:, k);
        uPrediction = uInf + KMPC*(x - xInf);
        u = uPrediction(1:nu);

        uHist(:, k) = u;
        xHist(:, k + 1) = Ad*x + Bd*u;
        yHist(:, k + 1) = Cd*xHist(:, k + 1);
    end
end

function refHist = buildReferenceHistory(refSchedule, sim_T, Ts, nOutputs)
    nSteps = round(sim_T / Ts);
    refHist = zeros(nOutputs, nSteps + 1);
    refSteps = [refSchedule.sampleStep];
    refValues = vertcat(refSchedule.value);

    for k = 1:nSteps + 1
        refIdx = find(refSteps <= k - 1, 1, 'last');
        if isempty(refIdx)
            refIdx = 1;
        end
        refHist(:, k) = refValues(refIdx, :).';
    end
end

function [phi, gamma, G, F, KMPC] = buildMpcMatrices( ...
    Ad, Bd, N, P, Q, R)
    nx = size(Ad, 1);
    nu = size(Bd, 2);
    phi = zeros(N*nx, nx);
    gamma = zeros(N*nx, N*nu);

    for i = 1:N
        rowIdx = (i - 1)*nx + (1:nx);
        phi(rowIdx, :) = Ad^i;
        for j = 1:i
            colIdx = (j - 1)*nu + (1:nu);
            gamma(rowIdx, colIdx) = Ad^(i - j)*Bd;
        end
    end

    omega = [];
    for i = 1:N - 1
        omega = blkdiag(omega, Q);
    end
    omega = blkdiag(omega, P);

    psi = [];
    for i = 1:N
        psi = blkdiag(psi, R);
    end

    G = 2*(psi + gamma'*omega*gamma);
    G = 0.5*(G + G');
    F = 2*gamma'*omega*phi;

    [cholFactor, failureFlag] = chol(G);
    if failureFlag == 0
        KMPC = -(cholFactor \ (cholFactor' \ F));
    else
        KMPC = -(G \ F);
    end
end

function validateWeightResults(P, Q, R, fixedRIndex)
    if any(~isfinite(P), 'all') || any(~isfinite(Q), 'all') || ...
            any(~isfinite(R), 'all')
        error('Weight optimization returned non-finite matrix entries.');
    end
    if min(eig((P + P')/2)) < 0 || min(eig((Q + Q')/2)) < 0
        error('Weight optimization returned a negative penalty matrix.');
    end
    rDiagonal = diag(double(R));
    if rDiagonal(fixedRIndex) <= 0
        error('R must contain the fixed strictly positive diagonal entry.');
    end
end

function saveConfigAtomically(jsonFile, P, Q, R)
    jsonFile = char(jsonFile);
    temporaryFile = [jsonFile '.tuning.tmp'];
    backupFile = [jsonFile '.tuning.bak'];
    cleanup = onCleanup(@() deleteTemporaryFile(temporaryFile));

    originalText = fileread(jsonFile);
    [objectStart, objectEnd] = findPenalMatricesObject(originalText);

    penalMatrices = struct('P', P, 'Q', Q, 'R', R);
    encodedObject = jsonencode(penalMatrices, 'PrettyPrint', true);
    updatedText = [originalText(1:objectStart - 1), encodedObject, ...
        originalText(objectEnd + 1:end)];

    jsondecode(updatedText);

    fileId = fopen(temporaryFile, 'w', 'n', 'UTF-8');
    if fileId < 0
        error('Unable to open temporary JSON file: %s', temporaryFile);
    end
    fprintf(fileId, '%s', updatedText);
    fclose(fileId);

    if isfile(jsonFile)
        copyfile(jsonFile, backupFile);
    end
    movefile(temporaryFile, jsonFile, 'f');
end

function [objectStart, objectEnd] = findPenalMatricesObject(jsonText)
    key = '"penalMatrices"';
    keyLocations = strfind(jsonText, key);
    if numel(keyLocations) ~= 1
        error(['Expected exactly one "penalMatrices" property; found %d. ' ...
            'The JSON file was not modified.'], numel(keyLocations));
    end

    cursor = keyLocations + strlength(key);
    while cursor <= strlength(jsonText) && isJsonWhitespace(jsonText(cursor))
        cursor = cursor + 1;
    end
    if cursor > strlength(jsonText) || jsonText(cursor) ~= ':'
        error('The penalMatrices property is malformed. The JSON was not modified.');
    end

    cursor = cursor + 1;
    while cursor <= strlength(jsonText) && isJsonWhitespace(jsonText(cursor))
        cursor = cursor + 1;
    end
    if cursor > strlength(jsonText) || jsonText(cursor) ~= '{'
        error('penalMatrices must contain a JSON object. The JSON was not modified.');
    end

    objectStart = cursor;
    objectEnd = findMatchingJsonBrace(jsonText, objectStart);
end

function objectEnd = findMatchingJsonBrace(jsonText, objectStart)
    depth = 0;
    inString = false;
    escaped = false;

    for cursor = objectStart:strlength(jsonText)
        character = jsonText(cursor);
        if inString
            if escaped
                escaped = false;
            elseif character == '\'
                escaped = true;
            elseif character == '"'
                inString = false;
            end
            continue;
        end

        if character == '"'
            inString = true;
        elseif character == '{'
            depth = depth + 1;
        elseif character == '}'
            depth = depth - 1;
            if depth == 0
                objectEnd = cursor;
                return;
            end
        end
    end

    error('Unable to find the end of the penalMatrices object.');
end

function result = isJsonWhitespace(character)
    result = character == ' ' || character == char(9) || ...
        character == char(10) || character == char(13);
end

function deleteTemporaryFile(temporaryFile)
    if isfile(temporaryFile)
        delete(temporaryFile);
    end
end
