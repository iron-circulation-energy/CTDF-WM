function w = policyBaseStock(ctx, lib)
%POLICYBASESTOCK Implement the base-stock policy corresponding to critical circulating mass in the full environment:
%   plant-side free-iron target F* = δ^D·D_max (allocated by capacity share), station-side free-oxide target O* = δ^U·U_max,
%   normal-period replenishment follows throughput (omega = kRes), with no ammonia co-firing. Parameters may exceed policy-library ranges; clip embeddings to their ranges.
%   For the same policy in the fluid model, see fluidLoopSim.

st = ctx.stats;
nP = ctx.topo.nP;
nR = ctx.topo.nR;
kRes = st.deltaD * st.Dmax / max(st.deltaDbar, 1e-9);
kOx = st.deltaU * st.Umax / max(st.deltaUbar, 1e-9);
w.id = zeros(nP + nR + 1, 1);
w.kRes = kRes * ones(nP, 1);
w.band = ones(nP, 1);
w.thNH3 = zeros(nP, 1);
w.kapRho = ones(nR, 1);
w.kOx = kOx * ones(nR, 1);
w.omega = kRes;
w.psi = 1;
w.hubDays = 1;
w.fwd = 0;
w.emb = policyEmbedding(w, lib.ranges);
w.name = 'baseStock';
end
