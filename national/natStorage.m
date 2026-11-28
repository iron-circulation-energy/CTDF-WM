function s = natStorage(r, d, eta, lambda, pinQ, years)
%NATSTORAGE Storage requirements of a firm "wind/solar + seasonal storage" supply unit (daily sequent-peak method with efficiency).
%   s = natStorage(r, d, eta, lambda, pinQ, years)
%   r       Y×365 daily mean capacity factors of the wind/solar mix (daily mean output per unit of installed wind/solar capacity)
%   d       Y×365 daily mean load (normalized to long-term mean load 1)
%   eta     Storage round-trip efficiency (surplus energy → deliverable energy)
%   lambda  Wind/solar overbuild factor (≥ 1, relative to energy-balancing capacity K*)
%   pinQ    Charging power equals the pinQ quantile of positive surplus power (1 is the maximum); surplus above charging power is curtailed.
%   years   Optional actual calendar years, one per matrix row, strictly increasing and consecutive. If omitted, the caller guarantees rows
%           are chronologically adjacent synthetic year segments; nonconsecutive observed years must not be passed as adjacent rows.
%   Units: power normalized to mean load 1 (per 1 MW of mean load); energy in "mean-load days" (1 = 24 MWh/MW).
%
%   Method:
%     1 Energy-balancing capacity K*: η·Σ min(u⁺, P_in) = Σ u⁻, u = K·r − d (full record, solved by bisection); K = λ·K*.
%     2 Sequent peak (cyclic): z_t = max(0, z_{t−1} + u⁻_t − η·min(u⁺_t, P_in)), where z is the deficit from full storage;
%       repeat using the first pass's final value as the initial value; S = max z (minimum storage energy avoiding shortages across the full record, on a deliverable-energy basis).
%     3 Storage service: discharge power P_dis = max u⁻; annual discharge E_out = Σu⁻/Y; annual charging E_in = E_out/η;
%       discharge utilization hours h_out = 24·E_out/P_dis; charging utilization hours h_in = 24·E_in/P_in;
%       full-power autonomy days D = S/P_dis (same definition of D as in cost model natCost).
%   Output s: K, Kstar, Pin, S, peakDis, Eout, Ein, hOut, hIn, D, curt (curtailment as a share of wind/solar generation),
%           direct (wind/solar directly supplied as a share of load), z, de, ch (Y×365: deficit, daily energy shortage, daily charging energy).
%   Reference: the sequent-peak method is a classic reservoir-operation calculation; for determining storage-energy needs of 100% wind/solar systems using multiyear reanalysis,
%   see Ruhnau & Qvist (2022, Environ. Res. Lett. 17:044018).

if nargin < 4 || isempty(lambda)
    lambda = 1;
end
if nargin < 5 || isempty(pinQ)
    pinQ = 1;
end
if ~isscalar(lambda) || ~isfinite(lambda) || lambda < 1
    error('natStorage:lambda', 'The common service reference requires lambda >= 1.');
end
validateattributes(eta, {'numeric'}, {'scalar','finite','>',0,'<=',1});
validateattributes(pinQ, {'numeric'}, {'scalar','finite','>',0,'<=',1});
validateattributes(r, {'numeric'}, {'nonnegative','finite','nonempty'});
validateattributes(d, {'numeric'}, {'nonnegative','finite','size',size(r)});
[Y, nd] = size(r);
if nargin < 6
    years = [];
end
if ~isempty(years) && (~isnumeric(years) || ~isreal(years) || ~isvector(years) || ...
        numel(years)~=Y || any(~isfinite(years)) || any(years~=fix(years)) || any(diff(years(:))~=1))
    error('natStorage:nonConsecutiveYears', ...
        'Provided years must match the rows and be strictly increasing consecutive integer calendar years.');
end
x = reshape(r', [], 1);
y = reshape(d', [], 1);
bal = @(K) balance(K, x, y, eta, pinQ);
lo = 0;
hi = 1;
it = 0;
while bal(hi) < 0
    hi = 2 * hi;
    it = it + 1;
    if it > 20
        error('natStorage:balance', 'Wind/PV output is too low to achieve energy balance.');
    end
end
for it = 1:80
    m = (lo + hi) / 2;
    if bal(m) < 0
        lo = m;
    else
        hi = m;
    end
    if hi-lo <= 1e-12*max(1,hi)
        break;
    end
end
Kstar = hi;
K = lambda * Kstar;
[~, ch, de, Pin] = balance(K, x, y, eta, pinQ);
% Cyclic route sizing below supplies the converged deficit trajectory.
z = zeros(numel(x), 1);
s.K = K;
s.Kstar = Kstar;
s.Pin = Pin;
s.S = max(z);
s.peakDis = max(de);
s.Eout = sum(de) / Y;
s.Ein = s.Eout / eta;
s.hOut = 24 * s.Eout / max(s.peakDis, eps);
s.hIn = 24 * s.Ein / max(Pin, eps);
s.D = s.S / max(s.peakDis, eps);
gen = K * sum(x);
s.direct = sum(min(K * x, y)) / sum(y);
s.curt = max(0, gen - sum(min(K * x, y)) - sum(de) / eta) / gen;
s.z = reshape(z, nd, Y)';
s.de = reshape(de, nd, Y)';
s.ch = reshape(ch, nd, Y)';
s.chAvailable = s.ch;
s.years = years(:)';
s = natRouteService(s, eta);
end

function [f, ch, de, Pin] = balance(K, x, y, eta, pinQ)
u = K * x - y;
sur = max(u, 0);
de = max(-u, 0);
pos = sur(sur > 0);
if isempty(pos)
    Pin = 0;
else
    Pin = quantileLin(pos, pinQ);
end
ch = min(sur, Pin);
f = eta * sum(ch) - sum(de);
end
