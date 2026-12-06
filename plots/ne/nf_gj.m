function [polys, names, lines] = nf_gj(f)
%NF_GJ 读取 GeoJSON：面要素（省级行政区，环列表）、名称与线要素（境界线、断续线），坐标为经纬度，原样返回不做简化
polys = {};  names = {};  lines = {};
J = jsondecode(fileread(f));  F = J.features;  if ~iscell(F); F = num2cell(F); end
for i = 1:numel(F)
    g = F{i}.geometry;  if isempty(g) || ~isfield(g, 'coordinates'); continue; end
    if any(strcmp(g.type, {'LineString','MultiLineString'}))
        lines = [lines, nf_rings(g.coordinates)]; %#ok<AGROW>
        continue;
    end
    pr = F{i}.properties;  nm = '';
    if isfield(pr, 'name'); nm = char(pr.name); elseif isfield(pr, 'NAME'); nm = char(pr.NAME); end
    polys{end+1} = nf_rings(g.coordinates); %#ok<AGROW>
    names{end+1} = nm; %#ok<AGROW>
end
end

function R = nf_rings(c)
R = {};
if iscell(c); for k = 1:numel(c); R = [R, nf_rings(c{k})]; end; return; end %#ok<AGROW>
if isempty(c); return; end
sz = size(c);
if numel(sz) == 2 && sz(2) == 2
    R = {c};
elseif numel(sz) == 3 && sz(3) == 2
    for i = 1:sz(1); R{end+1} = reshape(c(i,:,:), [], 2); end %#ok<AGROW>
elseif numel(sz) == 4 && sz(4) == 2
    for i = 1:sz(1); for j = 1:sz(2); R{end+1} = reshape(c(i,j,:,:), [], 2); end; end %#ok<AGROW>
end
end
