function dio = solveDiophantineIO(A, B, C, D, d, hi, hp, hc)
%SOLVEDIOPHANTINEIO Recursive solution of the two Diophantine equations
% and the prediction matrix G (Laboratory_IO, slides 8-17 and 23-28).
%
% Model (CARIMA, slide 7):
%   A(z^-1) y(t) = B(z^-1) u(t-d-1) + C(z^-1)/D(z^-1) e(t)
%
% All polynomials are row vectors in powers of z^-1:  p = [p0 p1 ... pn]
%
% (3) C = A*D*E_j + z^-j F_j
% (6) E_j*B = C*G_{j-d} + z^(-j+d) H_{j-d}
%
% Outputs (struct dio):
%   E     - E_hp(z^-1) coefficients                  (1 x hp)
%   Eall  - row j holds E_j(z^-1), zero padded        (hp x hp)
%   F     - row j holds F_j(z^-1), j = 1..hp          (hp x nf+1)
%   g     - g0 ... g_{hp-d-1}                         (1 x hp-d)
%   H     - row (j-d) holds H_{j-d}(z^-1), j=d+1..hp  (hp-d x nh+1)
%   G     - prediction matrix, eq. (11), slide 17     (hp-hi+1 x hc)

    A = A(:).'; B = B(:).'; C = C(:).'; D = D(:).';

    At   = conv(A, D);              % A~(z^-1) = A(z^-1) D(z^-1)
    na_t = numel(At) - 1;           % na~ = na + nd
    nb   = numel(B) - 1;
    nc   = numel(C) - 1;

    nf = max(na_t - 1, nc - 1);     % nf = max(na + nd - 1, nc - j), largest for j = 1
    nh = max(nc, nb + d) - 1;       % nh = max(nc, nb + d) - 1

    %% ---- E_j, F_j : recursion (24)-(25), slide 25 ----
    e = zeros(1, hp);               % e(j) = e_{j-1}
    F = zeros(hp, nf + 1);

    % j = 1 :  e0 = c0 ,  f_i^1 = c_{i+1} - e0 * a~_{i+1}
    e(1) = coef(C, 0);
    for i = 0:nf
        F(1, i + 1) = coef(C, i + 1) - e(1) * coef(At, i + 1);
    end

    % j >= 2 : e_{j-1} = f_0^{j-1} ,  f_i^j = f_{i+1}^{j-1} - e_{j-1} * a~_{i+1}
    for j = 2:hp
        e(j) = F(j - 1, 1);
        for i = 0:nf
            F(j, i + 1) = coef(F(j - 1, :), i + 1) - e(j) * coef(At, i + 1);
        end
    end

    Eall = zeros(hp, hp);
    for j = 1:hp
        Eall(j, 1:j) = e(1:j);      % E_j = E_{j-1} + e_{j-1} z^(-j+1), eq. (24)
    end

    %% ---- G_{j-d}, H_{j-d} : recursion (29)-(30), slides 27-28 ----
    Bt = conv(B, e(1:d + 1));       % B~(z^-1) = B(z^-1) E_{d+1}(z^-1)
    nG = hp - d;

    g = zeros(1, nG);               % g(k) = g_{k-1}
    H = zeros(nG, nh + 1);          % row k = H_k(z^-1), k = j - d

    % j = d+1 :  g0 = b~0 ,  h_i^1 = b~_{i+1} - g0 * c_{i+1}
    g(1) = coef(Bt, 0);
    for i = 0:nh
        H(1, i + 1) = coef(Bt, i + 1) - g(1) * coef(C, i + 1);
    end

    % j > d+1 : identification term by term of (30)
    %   z^-1 H_{j-d} = H_{j-d-1} - g_{j-d-1} C + e_{j-1} z^-d B
    %   z^0 term   :  g_{j-d-1}  = h_0^{j-d-1} + e_{j-1} b_{-d}
    %                 (b_{-d} = 0 for d >= 1 -> g_{j-d-1} = h_0^{j-d-1}, as on slide 28;
    %                  for d = 0 the term e_{j-1} b_0 remains)
    %   z^-(i+1)   :  h_i^{j-d} = h_{i+1}^{j-d-1} - g_{j-d-1} c_{i+1} + e_{j-1} b_{i+1-d}
    for j = d + 2:hp
        k   = j - d;
        ej1 = e(j);                 % e_{j-1}
        g(k) = H(k - 1, 1) + ej1 * coef(B, -d);
        for i = 0:nh
            H(k, i + 1) = coef(H(k - 1, :), i + 1) - g(k) * coef(C, i + 1) ...
                          + ej1 * coef(B, i + 1 - d);
        end
    end

    %% ---- Prediction matrix, eq. (10)-(11), slide 17 ----
    Gfull = zeros(nG, nG);          % rows j = d+1..hp, columns D u(t) ... D u(t+hp-d-1)
    for r = 1:nG
        for c = 1:r
            Gfull(r, c) = g(r - c + 1);
        end
    end
    % first hi-d-1 rows eliminated (hi >= d+1), last columns eliminated (hc)
    G = Gfull(hi - d:nG, 1:hc);

    %% ---- Validation of (3) and (6) ----
    for j = 1:hp
        Ej  = e(1:j);
        res = padd(C, j + nf + 1 + na_t) - padd(conv(At, Ej), j + nf + 1 + na_t) ...
              - padd([zeros(1, j), F(j, :)], j + nf + 1 + na_t);
        if max(abs(res)) > 1e-8
            warning('Diophantine equation (3) not satisfied for j = %d', j);
        end
        if j >= d + 1
            k = j - d;
            n = numel(Ej) + nb + numel(C) + k + nh + 2;
            res = padd(conv(Ej, B), n) - padd(conv(C, g(1:k)), n) ...
                  - padd([zeros(1, k), H(k, :)], n);
            if max(abs(res)) > 1e-8
                warning('Diophantine equation (6) not satisfied for j = %d', j);
            end
        end
    end

    dio = struct('E', e, 'Eall', Eall, 'F', F, 'g', g, 'H', H, ...
                 'Gfull', Gfull, 'G', G, 'nf', nf, 'nh', nh);
end

function v = coef(p, i)
% coefficient of z^-i (0 outside the polynomial degree)
    if i >= 0 && i + 1 <= numel(p)
        v = p(i + 1);
    else
        v = 0;
    end
end

function q = padd(p, n)
    q = zeros(1, n);
    q(1:numel(p)) = p;
end
