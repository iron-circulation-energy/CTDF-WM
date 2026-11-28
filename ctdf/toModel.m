function X = toModel(S, c, norm)
%TOMODEL Raw state → model coordinates (samples in columns). Scale material components to the simplex summing to n; standardize other components.
%   S: D×M (raw), c: 1×M or scalar (total circulating iron mass per sample).

n = norm.n;
c = reshape(c, 1, []);
X = zeros(size(S), 'like', S);
X(1:n, :) = norm.matScale * S(1:n, :) ./ c;
X(n + 1:end, :) = (S(n + 1:end, :) - norm.mu) ./ norm.sd;
end
