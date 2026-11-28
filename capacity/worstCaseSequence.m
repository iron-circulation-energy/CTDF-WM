function seqs = worstCaseSequence(Dmax, Umax, gap, reps)
%WORSTCASESEQUENCE Adversarial event-sequence families under bounded disturbances (critical circulating-mass check).
%   'N' normal day, 'D' low-wind/solar day, 'U' surplus day; adjacent events have a gap-day recovery interval (A4).
%   Families: DU (alternating low-wind/solar and surplus, deficit first), UD (surplus first), DD (consecutive low-wind/solar events), UU (consecutive surplus events),
%       D1 (single low-wind/solar event), U1 (single surplus event). Each event uses the maximum duration D_max or U_max.
%   Output seqs: a structure with character row vectors as fields.

if nargin < 4
    reps = 3;
end
Dm = round(Dmax);
Um = round(Umax);
N = repmat('N', 1, gap);
Dd = repmat('D', 1, Dm);
Uu = repmat('U', 1, Um);
seqs.DU = [repmat([N, Dd, N, Uu], 1, reps), N];
seqs.UD = [repmat([N, Uu, N, Dd], 1, reps), N];
seqs.DD = [repmat([N, Dd], 1, reps), N];
seqs.UU = [repmat([N, Uu], 1, reps), N];
seqs.D1 = [N, Dd, N];
seqs.U1 = [N, Uu, N];
end
