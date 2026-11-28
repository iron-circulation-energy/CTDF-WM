function X = sampleDirichlet(alpha, n, B, rs)
%SAMPLEDIRICHLET Dirichlet(α·1) samples on the unit simplex (n×B, columns sum to 1).
%   Normalize n independent Gamma(α, 1) variables. For α = 1, normalize exponential variables; otherwise use Marsaglia–Tsang
%   rejection sampling (for α < 1, use the transformation Gamma(α+1)·U^(1/α)). All draws use the given random stream rs for reproducibility,
%   without requiring the Statistics Toolbox.

if ~isscalar(alpha) || ~isfinite(alpha) || alpha <= 0
    error('sampleDirichlet:alpha', 'Dirichlet concentration must be finite and positive.');
end
if alpha == 1
    G = -log(max(rand(rs, n, B), realmin));
else
    G = gammaMT(alpha, n, B, rs);
end
X = G ./ sum(G, 1);
end

function G = gammaMT(alpha, n, B, rs)
boost = 1;
a = alpha;
if alpha < 1
    a = alpha + 1;
    boost = rand(rs, n, B) .^ (1 / alpha);
end
d = a - 1 / 3;
c = 1 / sqrt(9 * d);
G = zeros(n, B);
todo = true(n, B);
while any(todo(:))
    m = nnz(todo);
    z = randn(rs, m, 1);
    v = (1 + c * z) .^ 3;
    u = rand(rs, m, 1);
    ok = v > 0 & log(u) < 0.5 * z .^ 2 + d - d * v + d * log(max(v, realmin));
    ids = find(todo);
    G(ids(ok)) = d * v(ok);
    todo(ids(ok)) = false;
end
G = G .* boost;
end
