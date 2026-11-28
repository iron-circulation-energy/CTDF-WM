function o = minCover(need, pmax, pmin, ok, enumMax)
%MINCOVER Unit commitment: select plants with minimum total minimum output and total capacity at least need (MW).
%   ok marks plants able to start (iron and ammonia suffice for full-day minimum generation). If available capacity is insufficient, start all available plants.
%   Enumerate all subsets when plant count ≤ enumMax; otherwise greedily add by descending capacity, then remove redundant plants by ascending capacity.

pmax = pmax(:);
pmin = pmin(:);
ok = logical(ok(:));
n = numel(pmax);
o = false(n, 1);
cand = find(ok);
if isempty(cand) || need <= 0
    return;
end
if sum(pmax(cand)) < need
    o(cand) = true;
    return;
end
m = numel(cand);
if m <= enumMax
    best = inf;
    bestMask = [];
    for code = 1:(2 ^ m - 1)
        mask = bitget(code, 1:m)' == 1;
        S = cand(mask);
        if sum(pmax(S)) >= need
            v = sum(pmin(S)) + 1e-6 * numel(S);
            if v < best
                best = v;
                bestMask = S;
            end
        end
    end
    o(bestMask) = true;
else
    [~, ord] = sort(pmax(cand), 'descend');
    capOn = 0;
    for r = 1:m
        if capOn >= need
            break;
        end
        o(cand(ord(r))) = true;
        capOn = capOn + pmax(cand(ord(r)));
    end
    on = find(o);
    [~, ord2] = sort(pmax(on), 'ascend');
    for r = 1:numel(on)
        i = on(ord2(r));
        if capOn - pmax(i) >= need
            o(i) = false;
            capOn = capOn - pmax(i);
        end
    end
end
end
