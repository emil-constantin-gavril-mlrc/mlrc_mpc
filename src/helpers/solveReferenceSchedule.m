function [xInfSchedule, uInfSchedule] = solveReferenceSchedule(Ad, Bd, Cd, refSchedule)
nRef = numel(refSchedule);
xInfSchedule = cell(nRef, 1);
uInfSchedule = cell(nRef, 1);

for i = 1:nRef
    r = refSchedule(i).value(:);
    [xInfSchedule{i}, uInfSchedule{i}] = solveSteadyStateTarget(Ad, Bd, Cd, r);
end
end

function [x_inf, u_inf] = solveSteadyStateTarget(Ad, Bd, Cd, r)
n = size(Ad, 1);
m = size(Bd, 2);
pOut = size(Cd, 1);

r = r(:);
if numel(r) ~= pOut
    error('Each reference value must have %d element(s).', pOut);
end

M = [(eye(n) - Ad), -Bd;
    Cd,            zeros(pOut, m)];
b = [zeros(n, 1); r];

sol = M \ b;
x_inf = sol(1:n);
u_inf = sol(n + 1:end);
end
