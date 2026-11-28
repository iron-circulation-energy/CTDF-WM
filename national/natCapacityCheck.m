function t = natCapacityCheck(svc, r, n, loopDays)
%NATCAPACITYCHECK Event-buffer mass and sequence-peak inventory for provincial firm-supply units (per 1 MW mean load, t/MW).
%   t = natCapacityCheck(svc, r, n, loopDays)
%   svc       Output of natStorage (using the iron pathway's round-trip efficiency), supplying daily deficit de and daily charging ch (mean load = 1)
%   r         Y×365 daily wind/solar portfolio capacity factors (for classifying low-wind/solar and surplus days)
%             Rows must be consecutive years; verify actual calendar years when svc.years is nonempty. Synthetic calls without years follow the same row-order convention.
%   loopDays  Closed-loop turnover time T_loop (d)
%   Daily required iron burn B_d = 24·de_d/(η_st·h_Fe), daily reduction A_d = 24·ch_d/e_red (t/d per MW mean load), net consumption net = B − A;
%   weather regimes follow regional classifyRegime: r divided by its first seasonal-harmonic baseline < regLow denotes low wind/solar, > regHigh denotes surplus;
%   quantiles for δ^D, δ^U, D_max, U_max match estimateStats (p.stats in params_default).
%     M_event = Φ̄·T_loop + δ^D·D_max + δ^U·U_max                 (critical circulating mass, excluding safety inventory)
%     M_sp  = 24·S/(η_st·h_Fe) + Φ̄·T_loop                      (iron inventory converted from sequence-peak stored energy + in-transit mass)
%   Their ratio relates buffering for the single longest event to cumulative seasonal deficits.

f = n.fe;
eOut = f.etaSt * f.hFe;
eRed = f.hFe * f.kappa / f.etaEl + f.eps;
B = 24 * svc.de / eOut;
A = 24 * svc.ch / eRed;
net = B - A;
[Y, nd] = size(r);
if isfield(svc,'years') && ~isempty(svc.years)
    years = svc.years;
    if ~isnumeric(years) || ~isreal(years) || ~isvector(years) || numel(years)~=Y || ...
            any(~isfinite(years)) || any(years~=fix(years)) || any(diff(years(:))~=1)
        error('natCapacityCheck:nonConsecutiveYears','Event statistics require consecutive integer calendar years matching the rows.');
    end
end
doy = repmat(1:nd, Y, 1);
th = 2 * pi * (1:nd)' / nd;
b = [ones(nd, 1), cos(th), sin(th)] \ mean(r, 1)';
base = b(1) + b(2) * cos(2 * pi * doy / nd) + b(3) * sin(2 * pi * doy / nd);
ratio = r ./ max(base, eps);
low = ratio < n.regime.low;
high = ratio > n.regime.high;
% Join actual consecutive year boundaries, without wrapping the record's last
% observation back to its first. The sizing cycle is not an observed event.
Dr = runLengths(reshape(low',1,[]));
Ur = runLengths(reshape(high',1,[]));
dpos = max(net(low), 0);
upos = max(-net(high), 0);
if isempty(dpos)
    dpos = 0;
end
if isempty(upos)
    upos = 0;
end
if isempty(Dr)
    Dr = 1;
end
if isempty(Ur)
    Ur = 1;
end
t.Phi = mean(B(:));
t.deltaD = quantileLin(dpos, n.stats.deltaQuantile);
t.deltaU = quantileLin(upos, n.stats.deltaQuantile);
t.Dmax = ceil(quantileLin(Dr, n.stats.dQuantile) - 1e-9);
t.Umax = ceil(quantileLin(Ur, n.stats.dQuantile) - 1e-9);
t.lowFreq = mean(low(:));
t.Mevent = t.Phi * loopDays + t.deltaD * t.Dmax + t.deltaU * t.Umax;
t.Msp = 24 * svc.S / eOut + t.Phi * loopDays;
end
