function emb = policyEmbedding(w, rg)
%POLICYEMBEDDING Joint-policy embedding: normalize each parameter to [0,1] using its range (clipped), then concatenate into a column vector.

nz = @(v, r) min(max((v(:) - r(1)) / (r(2) - r(1)), 0), 1);
plantPart = [nz(w.kRes, rg.kRes), nz(w.band, rg.band), nz(w.thNH3, rg.thNH3)]';
stationPart = [nz(w.kapRho, rg.kapRho), nz(w.kOx, rg.kOx)]';
logPart = [nz(w.omega, rg.omega); nz(w.psi, rg.psi); nz(w.hubDays, rg.hubDays); nz(w.fwd, rg.fwd)];
emb = [plantPart(:); stationPart(:); logPart];
end
