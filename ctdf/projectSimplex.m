function X = projectSimplex(Y, s)
%PROJECTSIMPLEX Euclidean projection of each column onto the scaled simplex {x ≥ 0, 1ᵀx = s} (Duchi et al. sorting algorithm, O(n log n)).
%   Terminal projection Π: Euclidean projection onto a closed convex set is 1-Lipschitz, hence W_p(Π#q, m) ≤ W_p(q, m).
%   Y: n×B; s: scalar or 1×B.

[n, B] = size(Y);
if isscalar(s)
    s = s * ones(1, B, 'like', Y);
end
U = sort(Y, 1, 'descend');
css = cumsum(U, 1) - s;
ind = (1:n)';
cond = U - css ./ ind > 0;
rho = sum(cond, 1);                         % Largest index satisfying the condition (monotonicity ensures a prefix)
rho = max(rho, 1);
lin = sub2ind([n, B], rho, 1:B);
theta = css(lin) ./ rho;
X = max(Y - theta, 0);
end
