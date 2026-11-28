function a = waterfill(E, cap, wts)
%WATERFILL Allocate total E by weights with per-item ceilings cap (water filling), redistributing excess among unsaturated items by weight.
%   Used to allocate system required and substitutable energy to plants. Cap the total at Σcap if exceeded.

cap = max(cap(:), 0);
wts = max(wts(:), 0);
n = numel(cap);
a = zeros(n, 1);
E = min(max(E, 0), sum(cap));
free = cap > 0 & wts > 0;
rem = E;
for it = 1:n + 1
    if rem <= 1e-9 * max(1, E) || ~any(free)
        break;
    end
    ww = wts .* free;
    add = rem * ww / sum(ww);
    room = cap - a;
    over = free & (add >= room);
    if any(over)
        a(over) = cap(over);
        free = free & ~over;
        rem = E - sum(a);
    else
        a = a + add;
        rem = 0;
    end
end
end
