function [R, S, T, gam] = computeRST_IO(dio, C, d, hi, hp, hc, lambda)
%COMPUTERST_IO Predictive control law in polynomial (RST) form
% (Laboratory_IO, slides 19-21).
%
% (16)  u*_d = (G'G + lambda*I_hc)^-1 G' [w - y0]
%       gamma_j, j = hi..hp = first row of (G'G + lambda*I_hc)^-1 G'
%
% (19)  R(z^-1) = C(z^-1) + sum_j gamma_j z^-1 H_{j-d}(z^-1)
%       S(z^-1) = sum_j gamma_j F_j(z^-1)
%       T(z^-1) = C(z^-1) sum_j gamma_j z^(-hp+j)
%
% (20)  R(z^-1) D(z^-1) u(t) + S(z^-1) y(t) = T(z^-1) w(t+hp)

    C = C(:).';
    G = dio.G;

    Kgpc = (G' * G + lambda * eye(hc)) \ G';
    gam  = Kgpc(1, :);                      % [gamma_hi ... gamma_hp]

    Fsel = dio.F(hi:hp, :);                 % F_j,      j = hi..hp
    Hsel = dio.H(hi - d:hp - d, :);         % H_{j-d},  j = hi..hp

    nc = numel(C) - 1;
    nh = size(dio.H, 2) - 1;

    R = zeros(1, max(nc + 1, nh + 2));
    R(1:nc + 1) = C;
    R(2:nh + 2) = R(2:nh + 2) + gam * Hsel; % z^-1 shifts H by one coefficient

    S = gam * Fsel;

    % sum_j gamma_j z^(-hp+j): coefficient of z^-(hp-j) is gamma_j
    T = conv(C, fliplr(gam));
end
