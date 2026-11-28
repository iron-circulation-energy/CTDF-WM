function out = natPortfolio(svc, pin, n, capCoal, saltOK, dLocal, loopDays, techs)
%NATPORTFOLIO Provincial long-duration storage portfolio optimization (daily capacity-expansion LP): multiple routes jointly meet the same discharge-demand sequence.
%   out = natPortfolio(svc, pin, n, capCoal, saltOK, dLocal, loopDays, techs)
%   svc       Common storage service from natStorage (de: Y×365 daily discharge demand; chAvailable: Y×365 available surplus energy; units: mean-load days)
%   pin       Charging electricity price (CNY/kWh)
%   n         params_national()
%   capCoal   Upper bound on retrofittable coal-plant discharge power (provincial mean load normalized to 1; shared by iron and ammonia fuel routes)
%   saltOK    Whether the province has suitable salt-cavern hydrogen storage conditions
%   dLocal    Intraprovincial rail-haul distance (km); loopDays intraprovincial closed-loop turnover time (d)
%   techs     Subset of routes in the portfolio (default {'Fe','H2S','H2T','NH3'}; a single route yields its optimal scale)
%
%   Decision variables (for each route r): discharge power P^dis_r, charging power P^ch_r, storage capacity E_r (deliverable-energy basis),
%   and daily discharge d_rt, charging c_rt, and inventory s_rt (cyclic boundary s_r,0 = s_r,T).
%     Σ_r d_rt = de_t，Σ_r c_rt ≤ ch_t，s_rt = s_r,t−1 + η_r c_rt − d_rt，0 ≤ s_rt ≤ E_r，d_rt ≤ P^dis_r，c_rt ≤ P^ch_r，
%     P^dis_Fe + P^dis_NH3 ≤ capCoal (both fuel routes reuse the same coal units);
%     when n.nh3.blendMax = β < 1, also impose co-firing constraint (1 − β)·d_NH3,t ≤ β·d_Fe,t (ammonia can only co-fire with iron powder; see below).
%   Objective: annualized total cost (CNY/year per MW of mean load):
%     Σ_r [a^dis_r P^dis_r + a^ch_r P^ch_r + 24·a^E_r E_r + 24·(v^out_r Σ_t d_rt + v^in Σ_t c_rt)/Y]，
%   Coefficients match natCost item by item (annuity + O&M; iron in-transit inventory, per-cycle losses, and rail freight are included in v^out).
%   Single-route assessment (natCost) can only select one route per province; portfolio optimization lets routes contribute according to their strengths: iron has low-cost storage capacity and discharge power,
%   but low round-trip efficiency; hydrogen and ammonia offer higher efficiency with more expensive storage or discharge power, complementing iron for long-duration versus frequent demand.
%   Output out: cost (CNY/year/MW mean load), costPerMWh (CNY/MWh discharged), share (discharged-energy shares by route),
%             Pdis, Pch, E (route scales), techs, ok.

if nargin < 8 || isempty(techs)
    techs = {'Fe', 'H2S', 'H2T', 'NH3'};
end
if ~saltOK
    techs = setdiff(techs, {'H2S'}, 'stable');
end
if capCoal <= 0
    techs = setdiff(techs, {'Fe', 'NH3'}, 'stable');
end
out = struct('ok', false, 'cost', NaN, 'costPerMWh', NaN, 'techs', {techs}, 'share', [], 'Pdis', [], 'Pch', [], 'E', []);
if isempty(techs)
    return;
end
de = reshape(svc.de', [], 1);
if isfield(svc, 'chAvailable')
    ch = reshape(svc.chAvailable', [], 1);
else
    ch = reshape(svc.ch', [], 1);
end
T = numel(de);
Y = size(svc.de, 1);
R = numel(techs);
cf = @(r, life) capitalFactor(r, life);
f = n.fe;
co = zeros(R, 6);                                   % [aDis, aCh, aE (CNY/year/MWh_out), vOut (CNY/MWh_out), vIn (CNY/MWh_in), η]
for k = 1:R
    switch techs{k}
        case 'Fe'
            kk = f.kappa / f.etaEl + f.eps / f.hFe;
            eOut = f.etaSt * f.hFe;
            perT = f.price * n.r + f.siloPerT * (cf(n.r, f.lifeSt) + n.om);          % CNY/year/t inventory
            co(k, :) = [f.capRetro * 1e3 * (cf(n.r, f.lifeRetro) + n.om), ...
                (n.fe.capEl * (f.kappa / f.etaEl) / kk + f.capRed / kk) * 1e3 * (cf(n.r, f.lifeSt) + n.om), ...
                perT / eOut, ...
                (loopDays / 365 * perT + f.loss * f.price + (n.rail.base1 + n.rail.perKm * dLocal) * (1 + f.mOx)) / eOut, ...
                pin * 1e3, eOut / (f.hFe * kk)];
        case {'H2S', 'H2T'}
            h = n.h2;
            st = h.storeSalt;
            if strcmp(techs{k}, 'H2T')
                st = h.storeTank;
            end
            co(k, :) = [h.capGT * 1e3 * (cf(n.r, h.life) + n.om), h.capEl * 1e3 * (cf(n.r, h.life) + n.om), ...
                st * 1e3 / h.etaGT * (cf(n.r, h.lifeStore) + n.om), 0, pin * 1e3, h.etaEl * h.etaGT];
        case 'NH3'
            h = n.nh3;
            k3 = h.h2PerNH3 / n.fe.etaEl + h.elSyn;
            co(k, :) = [h.capRetro * 1e3 * (cf(n.r, n.fe.lifeRetro) + n.om), ...
                (n.fe.capEl * (h.h2PerNH3 / n.fe.etaEl) / k3 + h.capSyn / k3) * 1e3 * (cf(n.r, h.life) + n.om), ...
                h.store * 1e3 / h.etaSt * (cf(n.r, h.lifeStore) + n.om), 0, pin * 1e3, h.etaSt / k3];
        otherwise
            error('natPortfolio:tech', 'Unknown route %s.', techs{k});
    end
end
% Variable layout: [P^dis, P^ch, E, d(1:T), c(1:T), s(1:T)] per route
nv = 3 + 3 * T;
N = R * nv;
iP = @(k) (k - 1) * nv + 1;
iC = @(k) (k - 1) * nv + 2;
iE = @(k) (k - 1) * nv + 3;
iD = @(k) (k - 1) * nv + 3 + (1:T)';
iCh = @(k) (k - 1) * nv + 3 + T + (1:T)';
iS = @(k) (k - 1) * nv + 3 + 2 * T + (1:T)';
fobj = zeros(N, 1);
for k = 1:R
    fobj(iP(k)) = co(k, 1);
    fobj(iC(k)) = co(k, 2);
    fobj(iE(k)) = 24 * co(k, 3);
    fobj(iD(k)) = 24 * co(k, 4) / Y;
    fobj(iCh(k)) = 24 * co(k, 5) / Y;
end
tt = (1:T)';
% Equalities: demand balance (T rows) and route inventory recurrence (R·T rows, cyclic boundary)
Jeq = zeros(0, 1);
Veq = zeros(0, 1);
Ieq = zeros(0, 1);
for k = 1:R
    Ieq = [Ieq; tt]; Jeq = [Jeq; iD(k)]; Veq = [Veq; ones(T, 1)]; %#ok<AGROW>
end
beq = de;
for k = 1:R
    rows = T * k + tt;
    prev = iS(k);
    prev = prev([T, 1:T - 1]);
    Ieq = [Ieq; rows; rows; rows; rows]; %#ok<AGROW>
    Jeq = [Jeq; iS(k); prev; iCh(k); iD(k)]; %#ok<AGROW>
    Veq = [Veq; ones(T, 1); -ones(T, 1); -co(k, 6) * ones(T, 1); ones(T, 1)]; %#ok<AGROW>
    beq = [beq; zeros(T, 1)]; %#ok<AGROW>
end
Aeq = sparse(Ieq, Jeq, Veq, T * (R + 1), N);
% Inequalities: charging ≤ available surplus (T rows); inventory ≤ E, discharge ≤ P^dis, charging ≤ P^ch (R·T rows each); shared coal capacity (1 row)
Ii = zeros(0, 1); Ji = zeros(0, 1); Vi = zeros(0, 1);
for k = 1:R
    Ii = [Ii; tt]; Ji = [Ji; iCh(k)]; Vi = [Vi; ones(T, 1)]; %#ok<AGROW>
end
bi = ch;
r0 = T;
for k = 1:R
    for blk = 1:3
        rows = r0 + tt;
        switch blk
            case 1
                Ii = [Ii; rows; rows]; Ji = [Ji; iS(k); repmat(iE(k), T, 1)]; %#ok<AGROW>
            case 2
                Ii = [Ii; rows; rows]; Ji = [Ji; iD(k); repmat(iP(k), T, 1)]; %#ok<AGROW>
            case 3
                Ii = [Ii; rows; rows]; Ji = [Ji; iCh(k); repmat(iC(k), T, 1)]; %#ok<AGROW>
        end
        Vi = [Vi; ones(T, 1); -ones(T, 1)]; %#ok<AGROW>
        bi = [bi; zeros(T, 1)]; %#ok<AGROW>
        r0 = r0 + T;
    end
end
fuel = find(ismember(techs, {'Fe', 'NH3'}));
if ~isempty(fuel)
    r0 = r0 + 1;
    for k = fuel(:)'
        Ii = [Ii; r0]; Ji = [Ji; iP(k)]; Vi = [Vi; 1]; %#ok<AGROW>
    end
    bi = [bi; capCoal];
end
% Ammonia co-firing limit β (n.nh3.blendMax < 1): ammonia supplies at most fraction β of fuel heat in a retrofitted boiler; another zero-carbon fuel (iron powder) supplies the rest in the same unit,
% i.e., daily (1 − β)·d_NH3,t − β·d_Fe,t ≤ 0 and power (1 − β)·P^dis_NH3 − β·P^dis_Fe ≤ 0; ammonia cannot supply electricity alone without an iron route.
beta = 1;
if isfield(n.nh3, 'blendMax') && ~isempty(n.nh3.blendMax)
    beta = n.nh3.blendMax;
end
kN = find(strcmp(techs, 'NH3'));
kF = find(strcmp(techs, 'Fe'));
if beta < 1 && ~isempty(kN)
    rows = r0 + tt;
    Ii = [Ii; rows]; Ji = [Ji; iD(kN)]; Vi = [Vi; (1 - beta) * ones(T, 1)];
    r1 = r0 + T + 1;
    Ii = [Ii; r1]; Ji = [Ji; iP(kN)]; Vi = [Vi; 1 - beta];
    if ~isempty(kF)
        Ii = [Ii; rows]; Ji = [Ji; iD(kF)]; Vi = [Vi; -beta * ones(T, 1)];
        Ii = [Ii; r1]; Ji = [Ji; iP(kF)]; Vi = [Vi; -beta];
    end
    bi = [bi; zeros(T + 1, 1)];
    r0 = r1; %#ok<NASGU>
end
Ain = sparse(Ii, Ji, Vi, numel(bi), N);
prob = struct('f', fobj, 'Aineq', Ain, 'bineq', bi, 'Aeq', Aeq, 'beq', beq, 'lb', zeros(N, 1), 'ub', inf(N, 1));
[x, fval, ef] = solveLP(prob, 'auto');
if ef ~= 1 || isempty(x)
    return;
end
out.ok = true;
out.cost = fval;
Eann = 24 * sum(de) / Y;                            % MWh/year (per MW of mean load)
out.costPerMWh = fval / max(Eann, eps);
out.share = zeros(1, R);
out.Pdis = zeros(1, R);
out.Pch = zeros(1, R);
out.E = zeros(1, R);
for k = 1:R
    out.share(k) = sum(x(iD(k))) / max(sum(de), eps);
    out.Pdis(k) = x(iP(k));
    out.Pch(k) = x(iC(k));
    out.E(k) = x(iE(k));
end
out.coef = co;
end

function v = capitalFactor(r, life)
if r == 0
    v = 1 ./ life;
else
    v = r ./ (-expm1(-life .* log1p(r)));
end
end
