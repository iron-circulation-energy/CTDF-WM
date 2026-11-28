function V = nullSpaceProj(V, nMat)
%NULLSPACEPROJ Null-space projection: material components v_mat ← v_mat − mean(v_mat), i.e., P = I − (1/n)·11ᵀ.
%   Do not project exogenous, auxiliary, or cost components. After projection, 1ᵀ·v_mat = 0, so the generative ODE strictly conserves mass;
%   P is an orthogonal projection, so ‖P·v − u‖ ≤ ‖v − u‖ for any target satisfying 1ᵀu = 0.

Vm = V(1:nMat, :);
V(1:nMat, :) = Vm - mean(Vm, 1);
end
