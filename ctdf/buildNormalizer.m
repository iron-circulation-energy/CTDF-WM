function norm = buildNormalizer(ds, ctx)
%BUILDNORMALIZER Coordinate-transform parameters for the world model.
%   Material components: x̃ = n·x / c maps the conservation set {x ≥ 0, 1ᵀx = c} to a scaled simplex summing to n (component magnitudes approximately 1);
%   other components (exogenous, auxiliary, costs): (v − μ)/σ, with a lower bound of 1e−6 on σ; use σ = 1 for constant components (σ < 1e−6).
%   Append log(c / cRef) to the conditioning input, where cRef is the median c among training states.

L = ctx.L;
n = L.n;
S = double(ds.S(L.iOther, :));
mu = mean(S, 2);
sd = std(S, 0, 2);
sd(sd < 1e-6) = 1;
norm.n = n;
norm.matScale = n;
norm.mu = mu;
norm.sd = sd;
norm.cRef = median(ds.c);
norm.D = L.D;
end
