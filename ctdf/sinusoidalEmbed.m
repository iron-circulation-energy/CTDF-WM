function te = sinusoidalEmbed(t, dT)
%SINUSOIDALEMBED Sinusoidal embedding of flow time t ∈ [0,1] (dT dimensions, geometrically spaced frequencies from 1~1000).
%   t: 1×B; te: dT×B, same type as t (numeric, gpuArray, or dlarray).

half = floor(dT / 2);
k = (0:half - 1)';
freq = exp(log(1000) * k / max(half - 1, 1));
if isa(t, 'dlarray')
    freq = cast(freq, 'like', extractdata(t));
else
    freq = cast(freq, 'like', t);
end
ang = 2 * pi * freq .* t;
te = [sin(ang); cos(ang)];
if size(te, 1) < dT
    te = [te; zeros(dT - size(te, 1), size(t, 2), 'like', te)];
end
end
