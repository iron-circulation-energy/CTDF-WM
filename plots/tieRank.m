function [rk, tied] = tieRank(mu, tol)
%TIERANK Tied ranks: methods whose means differ by no more than relative tolerance tol (default 0.1%) share a rank (lower is better).
%   rk(i) = 1 + number of methods clearly below mu(i); tied(i) is true if another method ties with it.
if nargin < 2
    tol = 1e-3;
end
n = numel(mu);
rk = nan(1, n);
tied = false(1, n);
for i = 1:n
    if ~isfinite(mu(i)), continue; end
    d = (mu(i) - mu) ./ max(abs(mu(i)), eps);
    rk(i) = 1 + nnz(d > tol & isfinite(mu));
    tied(i) = nnz(abs(d) <= tol & isfinite(mu)) > 1;
end
end
