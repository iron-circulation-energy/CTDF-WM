function nf_bubbles(ax, Dt, M, Mref, unit)
%NF_BUBBLES 省份形心处的气泡（补充图 N02 画风）：M > 0 为实心赭色圆（半透明），其余省份按 Mref 画空心赭色圆；
%  标注 M 最大的 8 个省份的“英文名 数值 单位”
st = Dt.st;  T = Dt.R.T;  acc = Dt.col.ctdf;
cent = nf_centroid_rows(Dt);
en = provEnglish(tcol(T, 'short', tcol(T, 'name', {})));
mx = max([M(:); Mref(:)], [], 'omitnan');  if ~(mx > 0); return; end
k = 260/mx;
ref = ~(M > 0) & Mref > 0 & all(isfinite(cent), 2);
has = M > 0 & all(isfinite(cent), 2);
scatter(ax, cent(ref,1), cent(ref,2), 8 + Mref(ref)*k, acc, 'LineWidth', 0.7, 'MarkerEdgeAlpha', 0.5);
scatter(ax, cent(has,1), cent(has,2), 8 + M(has)*k, acc, 'filled', 'MarkerFaceAlpha', 0.45, 'MarkerEdgeColor', acc, 'LineWidth', 0.8);
[~, o] = sort(M, 'descend');  box = zeros(0, 4);                % 已放标注的外接框 [x1 x2 y1 y2]，逐个避让
for q = o(1:min(6, numel(o)))'
    if ~(M(q) > 0) || ~all(isfinite(cent(q,:))); continue; end
    s = sprintf('%s %.3g %s', en{q}, M(q), unit);  w = 0.80*numel(s);  h = 2.0;
    cand = [1.0 0.6; 1.0 -2.6; -1.0 - w 0.6; -1.0 - w -2.6; 1.0 3.0; -1.0 - w 3.0; 1.0 -5.0; -1.0 - w -5.0];
    pos = cand(1,:);
    for r = 1:size(cand, 1)
        b = [cent(q,1) + cand(r,1), cent(q,1) + cand(r,1) + w, cent(q,2) + cand(r,2), cent(q,2) + cand(r,2) + h];
        if b(2) > 126.5 || b(1) < 73.5; continue; end                  % 不压南海诸岛附图、不出框
        if ~any(b(1) < box(:,2) & b(2) > box(:,1) & b(3) < box(:,4) & b(4) > box(:,3)); pos = cand(r,:); break; end
    end
    b = [cent(q,1) + pos(1), cent(q,1) + pos(1) + w, cent(q,2) + pos(2), cent(q,2) + pos(2) + h];  box(end+1,:) = b; %#ok<AGROW>
    text(ax, b(1), b(3), s, 'FontName', st.font, 'FontWeight', 'bold', 'FontSize', 10, 'Color', st.ink, ...
         'VerticalAlignment', 'bottom');
end
end

function cent = nf_centroid_rows(Dt)
geo = Dt.geo;  nm = nf_key(tcol(Dt.R.T, 'name', {}));  gk = nf_key(geo.names);
cent = nan(numel(nm), 2);
for i = 1:numel(nm)
    k = find(strcmp(gk, nm{i}), 1);  if isempty(k); continue; end
    best = 0;
    for q = 1:numel(geo.polys{k})
        P = geo.polys{k}{q};  if max(P(:,2)) < 18; continue; end
        x = P(:,1);  y = P(:,2);  x2 = circshift(x, -1);  y2 = circshift(y, -1);
        a = x.*y2 - x2.*y;  A = sum(a)/2;
        if abs(A) > best; best = abs(A); cent(i,:) = [sum((x + x2).*a) sum((y + y2).*a)]/(6*A); end
    end
end
end
