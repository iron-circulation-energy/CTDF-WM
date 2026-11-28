function [loss, grads, l1, l2] = td2Loss(net, Xt1, u1, Xt2, u2, cond, wEmb, t, gamma, meta, cfg)
%TD2LOSS Conservation-constrained TD²-CFM loss and gradients with respect to network parameters (called by dlfeval).
%   L(θ) = (1−γ)·E‖P·v_θ(X_t | s, w, t) − (S′ − X_0)‖² + γ·E‖P·v_θ(X̂_t | s, w, t) − P·v_θ̄(X̂_t | s′, w, t)‖²
%   First term: X_t = (1−t)·X_0 + t·S′ (straight path), regressing the one-step transition's conditional velocity;
%   second term: X̂_t is the target-network state integrated from X_0 to t under condition (s′, w), regressing the target network's projected velocity (bootstrapping).
%   With a Dirichlet source, both targets satisfy 1ᵀu_mat = 0, and projection does not increase the loss.
%   The Gaussian-source control model's one-step target does not satisfy this condition.
%   At γ = 0 only the first term remains (the one-step model used for stepwise M3 rollout). Average loss over dimension D.
%   Inputs Xt1, u1, Xt2, u2, cond, wEmb, t are numeric arrays; net is a struct of dlarray parameters.

D = meta.dimX;
c = velocityCondition(net, cond, wEmb);
v1 = velocityForward(net, Xt1, cond, wEmb, t, meta, c);
if cfg.useNullSpaceProj
    v1 = nullSpaceProj(v1, cfg.nMat);
end
l1 = mean(sum((v1 - u1) .^ 2, 1)) / D;
if gamma > 0
    v2 = velocityForward(net, Xt2, cond, wEmb, t, meta, c);
    if cfg.useNullSpaceProj
        v2 = nullSpaceProj(v2, cfg.nMat);
    end
    l2 = mean(sum((v2 - u2) .^ 2, 1)) / D;
    loss = (1 - gamma) * l1 + gamma * l2;
else
    l2 = 0 * l1;
    loss = l1;
end
grads = dlgradient(loss, net);
end
