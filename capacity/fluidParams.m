function fl = fluidParams(ctx, stats)
%FLUIDPARAMS Assemble fluid-model parameters from topology, statistics, and parameters (shared by critical-mass and event-risk numerical checks).
%   Recovery rate dR is mean normal-day surplus absorption capacity minus mean throughput (at least 0.25·Φ̄), representing inter-event state-of-charge recovery capability.

p = ctx.p;
fl.Phi = stats.Phi;
fl.deltaD = stats.deltaD;
fl.deltaU = stats.deltaU;
fl.Dmax = round(stats.Dmax);
fl.Umax = round(stats.Umax);
fl.dR = max(stats.Amean - stats.Phi, 0.25 * stats.Phi);
fl.share = ctx.shareP;
fl.tauFe = ctx.Tl.tauFe;
fl.tauOx = ctx.Tl.tauOx;
% Match the operational environment. Standalone fluidLoopSim callers may
% explicitly supply nonzero process queues for a separate theoretical model.
fl.tP = 0;
fl.tR = 0;
fl.tRed = 0;
fl.safeFe = p.plant.safetyFe(:);
fl.safeOx = sum(p.station.safetyOx);
fl.gap = ceil(max(fl.deltaD * fl.Dmax, fl.deltaU * fl.Umax) / fl.dR) + ...
    ceil(max(fl.tauFe + fl.tP + fl.tauOx + fl.tR + fl.tRed)) + 5;
end
