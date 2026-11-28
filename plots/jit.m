function d = jit(n, w)
%JIT Deterministic jitter (golden-ratio low-discrepancy sequence), n offsets in [−w/2, w/2]; no random-number dependency, making plots reproducible.
d = mod((1:n)' * 0.6180339887498949, 1) - 0.5;
d = w * d;
end
