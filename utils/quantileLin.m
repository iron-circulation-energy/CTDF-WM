function q = quantileLin(x, pr)
%QUANTILELIN Linearly interpolated quantile (R type 7: h = (n − 1)·p + 1; differs from MATLAB quantile defaults), without a Statistics Toolbox dependency.
%   x is a vector; pr contains probabilities (scalar or vector, range 0–1). Return NaN for an empty vector.

x = sort(x(:));
x = x(~isnan(x));
n = numel(x);
q = nan(size(pr));
if n == 0
    return;
end
for m = 1:numel(pr)
    h = (n - 1) * pr(m) + 1;
    lo = floor(h);
    hi = ceil(h);
    lo = min(max(lo, 1), n);
    hi = min(max(hi, 1), n);
    if lo == hi || x(lo) == x(hi)
        q(m) = x(lo);
    elseif isinf(x(hi))
        q(m) = x(hi);
    else
        q(m) = x(lo) + (h - lo) * (x(hi) - x(lo));
    end
end
end
