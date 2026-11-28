function X0 = sampleSource(meta, nMat, matScale, B, cfg, rs)
%SAMPLESOURCE Source distribution m_0: material components X0_mat = matScale·Dirichlet(α), in the relative interior of the conservation-feasible set;
%   exogenous, auxiliary, and cost components use N(0, I). When cfg.sourceType = 'gaussian', all components use N(0, I) (Dirichlet-source control and M4).
%   Output X0: D×B, with precision cfg.precision.

D = meta.dimX;
X0 = zeros(D, B);
switch lower(cfg.sourceType)
    case 'dirichlet'
        X0(1:nMat, :) = matScale * sampleDirichlet(cfg.alphaDir, nMat, B, rs);
        X0(nMat + 1:end, :) = randn(rs, D - nMat, B);
    case 'gaussian'
        X0 = randn(rs, D, B);
    otherwise
        error('sampleSource:type', 'Unknown source distribution %s.', cfg.sourceType);
end
X0 = cast(X0, cfg.precision);
end
