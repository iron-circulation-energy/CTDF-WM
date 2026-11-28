function [muFe, muOx] = computeMargins(S, ctx, spec)
%COMPUTEMARGINS Compute iron and rust margins from raw states (D×M, samples in columns; Eq. (16), H = T_loop):
%   μ^Fe_i = I^Fe_i + Σ_{d=1}^{H} â^Fe_{i,k+d} − Σ_{d=0}^{H−1} b̂_{i,k+d} − I̲^Fe_i
%   μ^Ox_j = S^Ox_j + Σ_{d=1}^{H} â^Ox_{j,k+d} − Σ_{d=0}^{H−1} ρ̂_{j,k+d} − S̲^Ox_j
%   â_{·,k+d} is the d-th pipeline slot of routes entering the node (arriving on day k+d−1, i.e., known pipeline arrivals);
%   b̂ converts the required energy sum EH over the first H days using plant capacity shares and nominal efficiencies; ρ̂ converts absorbable energy sum AH using reduction-power shares
%   and nominal specific energy consumption. Both are affine state functions μ = G·s + g0 (G gives the Lipschitz constant for shortage-exposure error).
%   Outputs: muFe (nP×M), muOx (nR×M), in t.

% By default, compute margins from dispatched in-transit quantities and nominal allocation, excluding shipments not yet dispatched by candidate policies;
% frozenPlanMargins gives margins for a fixed material plan.
if nargin<3 || isempty(spec), spec=ctx.margin; end
muFe = spec.GFe * S + spec.gFe0;
muOx = spec.GOx * S + spec.gOx0;
muFe = full(muFe);
muOx = full(muOx);
end
