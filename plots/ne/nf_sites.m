function S = nf_sites(p)
%NF_SITES 浩吉—长江走廊节点：还原站（R）、铁水联运枢纽（H）与改造电厂（P）的坐标、类型、英文名与装机
n = numel(p.site);
S.lon = [p.site.lon]';  S.lat = [p.site.lat]';
S.id = {p.site.id}';
S.type = cellfun(@(s) s(1), S.id);
S.name = cell(n, 1);
for k = 1:n; S.name{k} = siteEnglish(p.site(k).id, p.site(k).short); end
S.MW = nan(n, 1);
iP = find(S.type == 'P');
pm = p.plant.pmax(:);
S.MW(iP(1:min(numel(iP), numel(pm)))) = pm(1:min(numel(iP), numel(pm)));
S.rail = [];  S.river = [];
for k = 1:numel(p.siteLines)
    P = [p.siteLines(k).lon(:) p.siteLines(k).lat(:)];
    if strcmp(p.siteLines(k).style, 'rail'); S.rail = P; else; S.river = P; end
end
end
