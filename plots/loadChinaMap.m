function G = loadChinaMap()
%LOADCHINAMAP Read China's provincial basemap (plots/geo/china_map.mat, converted from user-supplied GeoJSON, EPSG:4490 longitude/latitude).
%   Fields: provName (province names converted from provNameCode), provRings (provincial polygon rings, nested cells, each ring K×2 [longitude, latitude]),
%   provLabel (largest-ring centroid), bndLines (boundaries including the South China Sea dashed line), bndIsNanhai (whether a South China Sea dashed-line segment), source (data description).
%   Raw data: plots/geo/china_provinces.geojson; cite the basemap's map-review approval number when using it in the paper.

persistent cache
if isempty(cache)
    f = fullfile(fileparts(mfilename('fullpath')), 'geo', 'china_map.mat');
    if ~isfile(f)
        error('loadChinaMap:file', 'Base-map file not found: %s.', f);
    end
    cache = load(f);
    % Names are stored as UTF-16 code units (uint16) to avoid version-dependent differences when reading UTF-8 character data
    cache.provName = cellfun(@(c) char(double(c)), cache.provNameCode, 'UniformOutput', false);
    cache.source = char(double(cache.sourceCode));
    cache.bndIsNanhai = logical(cache.bndIsNanhai);
end
G = cache;
end
