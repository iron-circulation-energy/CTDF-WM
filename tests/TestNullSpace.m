classdef TestNullSpace < matlab.unittest.TestCase
    %TESTNULLSPACE Null-space projection P = I − (1/n)11ᵀ: projected material components sum to zero; nonmaterial components are unchanged;
    %   for any target u satisfying 1ᵀu_mat = 0, ‖P·v − u‖ ≤ ‖v − u‖; P is idempotent.

    methods (Test)
        function testProperties(tc)
            rs = RandStream('twister', 'Seed', 8);
            n = 12;
            D = 30;
            B = 500;
            V = randn(rs, D, B);
            PV = nullSpaceProj(V, n);
            tc.verifyEqual(sum(PV(1:n, :), 1), zeros(1, B), 'AbsTol', 1e-12);
            tc.verifyEqual(PV(n + 1:end, :), V(n + 1:end, :));
            tc.verifyEqual(nullSpaceProj(PV, n), PV, 'AbsTol', 1e-12);
            U = randn(rs, D, B);
            U(1:n, :) = U(1:n, :) - mean(U(1:n, :), 1);
            tc.verifyLessThanOrEqual(sum((PV - U) .^ 2, 1), sum((V - U) .^ 2, 1) + 1e-12);
        end

        function testMatrixForm(tc)
            rs = RandStream('twister', 'Seed', 9);
            n = 6;
            v = randn(rs, n, 1);
            P = eye(n) - ones(n) / n;
            tc.verifyEqual(nullSpaceProj(v, n), P * v, 'AbsTol', 1e-14);
        end
    end
end
