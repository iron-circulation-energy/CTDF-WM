function f = eventFloor(e2, method)
%EVENTFLOOR Circulating-mass-independent component P_inf of event outage frequency: the method's mean event outage frequency for c in [M_crit, 2 M_crit].
%   Adding mass beyond the critical mass no longer reduces this component; it arises from plant-side limits (individual-plant storage and discharge power), rather than system circulating mass.
%   Compute the mass-dependent component as q = (P − P_inf)/(1 − P_inf) for direct comparison with geometric-tail calculations; conversely, P = P_inf + (1 − P_inf)·q_tail.
if nargin < 2 || isempty(method)
    method = 'M1';
end
Sm = e2.summary;
Mc = e2.capacity.M_crit;
m = tcol(Sm, 'method', {});
c = tcol(Sm, 'c');
y = tcol(Sm, 'eventF_mean');
sel = strcmp(m, method) & c >= Mc * (1 - 1e-9) & c <= 2 * Mc * (1 + 1e-9) & isfinite(y);
f = mean(y(sel));
if ~isfinite(f)
    f = 0;
end
f = min(max(f, 0), 0.99);
end
