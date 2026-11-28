function S = fromModel(X, c, norm)
%FROMMODEL Model coordinates → raw state (inverse of toModel).

n = norm.n;
c = reshape(c, 1, []);
S = zeros(size(X), 'like', X);
S(1:n, :) = X(1:n, :) .* c / norm.matScale;
S(n + 1:end, :) = X(n + 1:end, :) .* norm.sd + norm.mu;
end
