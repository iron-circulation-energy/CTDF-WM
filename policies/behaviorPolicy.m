function [a, perturbed, bs] = behaviorPolicy(obs, bs, lib, ctx, rs)
%BEHAVIORPOLICY Behavior policy for data collection.
%   Resample the joint policy every U(switchDays) days: with probability alignedProb, all agents share one prototype; otherwise sample independently and uniformly;
%   with probability epsExplore, apply bounded perturbations to daily actions (multiplicative lognormal perturbations to iron-combustion limits, planned reduction, and shipments,
%   flip commitment and ammonia co-firing states with flipProb, and add random shipment requests with addProb) to ensure state coverage.
%   Perturbed-day transitions violate a = π_w(s) and serve only as sources of subsequent states in world-model training, not as (s, w, s′) samples.
%   bs (behavior state) fields: id (current joint-policy index), daysLeft; pass an empty structure on the first call.
%   Update bs on the first day of each episode or when daysLeft is exhausted.

p = ctx.p;
if ~isfield(bs, 'daysLeft') || bs.daysLeft <= 0
    if rand(rs) < p.policy.alignedProb
        m = randi(rs, size(lib.alignedIds, 2));
        bs.id = lib.alignedIds(:, m);
    else
        bs.id = randi(rs, lib.nOpt, lib.nAgents, 1);
    end
    bs.daysLeft = randi(rs, p.policy.switchDays);
end
bs.daysLeft = bs.daysLeft - 1;
w = jointPolicy(lib, bs.id);
a = policyAct(obs, w, ctx);
perturbed = false;
if rand(rs) < p.policy.epsExplore
    perturbed = true;
    sg = p.policy.perturbSigma;
    a.bcap = a.bcap .* exp(sg * randn(rs, size(a.bcap)));
    a.rho = a.rho .* exp(sg * randn(rs, size(a.rho)));
    a.f = a.f .* exp(sg * randn(rs, size(a.f)));
    flipO = rand(rs, size(a.o)) < p.policy.flipProb;
    a.o(flipO) = ~a.o(flipO);
    turnOn = flipO & a.o & a.bcap <= 0;
    a.bcap(turnOn) = obs.x(ctx.idx.IFe(turnOn));          % Allow all inventory when flipping commitment on; the environment enforces feasibility
    flipB = rand(rs, size(a.beta)) < p.policy.flipProb;
    a.beta(flipB) = p.plant.betaMax(flipB) - a.beta(flipB);
    addMask = rand(rs, size(a.f)) < p.policy.addProb;
    a.f(addMask) = a.f(addMask) + p.policy.addFrac * obs.Fcap(addMask) .* rand(rs, nnz(addMask), 1);
end
end
