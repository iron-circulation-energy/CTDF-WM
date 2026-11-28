function fc = freeCapacity(x, g, mat, ctx, committed)
%FREECAPACITY Storage capacity minus current inventory, all in-transit material, and inbound shipments committed in this decision (t).

idx = ctx.idx;
comp = idx.nodeInv(g, mat);
cap = ctx.capInv(comp);
if mat == 1
    lines = ctx.inFe{g};
else
    lines = ctx.inOx{g};
end
intr = 0;
for e = lines
    intr = intr + sum(x(idx.q{e}));
end
if nargin < 5
    committed = zeros(ctx.topo.nE,1);
end
fc = max(cap - x(comp) - intr - sum(committed(lines)), 0);
end
