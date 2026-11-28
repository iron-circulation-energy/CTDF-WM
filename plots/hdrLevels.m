function lv = hdrLevels(Z, mass)
%HDRLEVELS Highest-density-region contour levels: return density thresholds such that regions above them contain the probability masses in mass (input ascending).
%   Return thresholds in ascending order (as required by contour levels).

z = sort(Z(:), 'descend');
c = cumsum(z) / max(sum(z), eps);
lv = zeros(size(mass));
for k = 1:numel(mass)
    i = find(c >= mass(k), 1, 'first');
    if isempty(i)
        i = numel(z);
    end
    lv(k) = z(i);
end
lv = unique(sort(lv(lv > 0)));
end
