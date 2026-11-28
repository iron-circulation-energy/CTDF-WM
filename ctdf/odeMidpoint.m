function X = odeMidpoint(net, X0, cond, wEmb, tEnd, nSteps, meta, cfg)
%ODEMIDPOINT Integrate the generative ODE dX/dt = P·v_θ(X | s, w, t) from t = 0 to tEnd using the midpoint method (per sample).
%   Per-sample step size h = tEnd/nSteps (TD² bootstrap targets use tEnd = t; sampling uses tEnd = 1):
%       X_{k+1} = X_k + h·v(X_k + (h/2)·v(X_k, t_k), t_k + h/2)。
%   When cfg.useNullSpaceProj is true, the velocity field is projected onto the null space, preserving the sum of material components throughout integration.
%   tEnd: 1×B or scalar.

B = size(X0, 2);
if isscalar(tEnd)
    tEnd = tEnd * ones(1, B, 'like', X0);
end
h = tEnd / nSteps;
X = X0;
tk = zeros(1, B, 'like', X0);
nMat = cfg.nMat;
c = velocityCondition(net, cond, wEmb);
for k = 1:nSteps
    v1 = velocityForward(net, X, cond, wEmb, tk, meta, c);
    if cfg.useNullSpaceProj
        v1 = nullSpaceProj(v1, nMat);
    end
    Xm = X + (h / 2) .* v1;
    v2 = velocityForward(net, Xm, cond, wEmb, tk + h / 2, meta, c);
    if cfg.useNullSpaceProj
        v2 = nullSpaceProj(v2, nMat);
    end
    X = X + h .* v2;
    tk = tk + h;
end
end
