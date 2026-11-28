function P = bezierArc(p0, p1, bend, n)
%BEZIERARC Quadratic Bezier arc: start p0, end p1 (1×2), control point offset from the midpoint along the normal by bend·|p1 − p0|; n points (default 60).
%   The sign of bend sets curvature direction (positive to the left when looking from p0 to p1).

if nargin < 4
    n = 60;
end
p0 = p0(:)';
p1 = p1(:)';
d = p1 - p0;
c = (p0 + p1) / 2 + bend * [-d(2), d(1)];
t = linspace(0, 1, n)';
P = (1 - t) .^ 2 .* p0 + 2 * (1 - t) .* t .* c + t .^ 2 .* p1;
end
