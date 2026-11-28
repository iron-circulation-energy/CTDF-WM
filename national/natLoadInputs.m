function N = natLoadInputs(n)
%NATLOADINPUTS Read national-assessment inputs (data/national/*.csv; sources and licenses in the README national-assessment data section) and organize by province.
%   N = natLoadInputs(n), where n = params_national(). Assessment covers 31 provincial-level administrative divisions (Hong Kong, Macao, and Taiwan lack 2019 provincial statistics;
%   still draw them on maps and label them not evaluated). Output N:
%     prov     31-row table: name, short, gb, lon, lat (label point), windMW, windHours, windCurt (%), pvMW, consGWh,
%              reShare, nhShare (%), phiW (wind share of capacity), hydroShare (hydropower share of consumption), saltTier (Inf if no salt-cavern record), saltSites,
%              gwAll, gwYoung (GW), nYoung, yearYoung (capacity-weighted mean commissioning year), coalLon, coalLat (capacity-weighted center of
%              units at risk of stranding; use all coal units if none, then the label point if still none), reLon, reLat (center of representative wind/solar points weighted by 2019 capacity),
%              dLocal (km, in-province rail distance from representative renewable points to units at risk of stranding = capacity-weighted great-circle distance × detour factor, minimum 50 km)
%     coal     Coal-plant table (GPPD), adding provIdx (0 for Hong Kong, Macao, Taiwan) and young (commissioning year ≥ n.coal.yearMin)
%     pts      Representative wind/solar point table: provIdx, kind ('wind'/'pv'), lon, lat, weight (within-province same-type point weight), key (cache filename)
%     uhv      UHV DC table: add fromIdx, toIdx
%     dHub     31×31 rail distances (km): dHub(h, i) is great-circle distance from province h's renewable center to province i's coal center × detour factor
%     names    31×1 province names (string)

d = n.dataDir;
rd = @(f) readtable(fullfile(d, f), 'Encoding', 'UTF-8', 'TextType', 'string', 'Delimiter', ',');
P = rd('provinces_cn.csv');
P = P(P.assessed == 1, :);
st = rd('prov_stats_2019.csv');
[ok, loc] = ismember(P.prov, st.prov);
if ~all(ok)
    error('natLoadInputs:prov', 'Provincial statistics are missing for: %s.', strjoin(P.prov(~ok), '、'));
end
st = st(loc, :);
nP = height(P);
T = table(P.prov, P.short, P.gb, P.labelLon, P.labelLat, 'VariableNames', {'name', 'short', 'gb', 'lon', 'lat'});
T.windMW = st.windMW;
T.windHours = st.windHours;
T.windCurt = st.windCurtPct;
T.pvMW = st.pvMW;
T.consGWh = st.consGWh;
T.reShare = st.reSharePct;
T.nhShare = st.nhSharePct;
T.phiW = st.windMW ./ max(st.windMW + st.pvMW, eps);
T.hydroShare = max(0, st.reSharePct - st.nhSharePct) / 100;   % 2019 hydropower consumption share (including imports from other regions)
names = T.name;

% Salt caverns
S = rd('salt_cn.csv');
T.saltTier = inf(nP, 1);
T.saltSites = strings(nP, 1);
[ok, loc] = ismember(S.prov, names);
T.saltTier(loc(ok)) = S.tier(ok);
T.saltSites(loc(ok)) = S.sites(ok);

% Coal power
C = rd('coal_plants_cn.csv');
[~, C.provIdx] = ismember(C.prov, names);
C.young = C.year >= n.coal.yearMin;           % Treat missing commissioning years (NaN) as units not at risk of stranding
T.gwAll = zeros(nP, 1);
T.gwYoung = zeros(nP, 1);
T.nYoung = zeros(nP, 1);
T.yearYoung = nan(nP, 1);
T.coalLon = T.lon;
T.coalLat = T.lat;
for i = 1:nP
    a = C.provIdx == i;
    y = a & C.young;
    T.gwAll(i) = sum(C.mw(a)) / 1e3;
    T.gwYoung(i) = sum(C.mw(y)) / 1e3;
    T.nYoung(i) = nnz(y);
    if any(y)
        T.yearYoung(i) = sum(C.year(y) .* C.mw(y)) / sum(C.mw(y));
        sel = y;
    else
        sel = a;
    end
    if any(sel)
        [T.coalLon(i), T.coalLat(i)] = wCentroid(C.lon(sel), C.lat(sel), C.mw(sel));
    end
end

% Representative wind/solar points
R = rd('re_points_cn.csv');
[ok, R.provIdx] = ismember(R.prov, names);
if ~all(ok)
    error('natLoadInputs:pts', 'Wind/PV representative sites include unknown provinces.');
end
R.key = compose("n%08.3f_%07.3f", R.lon, R.lat);
R.key = replace(R.key, '.', 'p');
T.reLon = T.lon;
T.reLat = T.lat;
T.dLocal = zeros(nP, 1);
for i = 1:nP
    kw = R.provIdx == i & R.kind == "wind";
    ks = R.provIdx == i & R.kind == "pv";
    lon = [R.lon(kw); R.lon(ks)];
    lat = [R.lat(kw); R.lat(ks)];
    w = [R.weight(kw) * T.windMW(i); R.weight(ks) * T.pvMW(i)];
    if sum(w) <= 0
        w = ones(size(w));
    end
    [T.reLon(i), T.reLat(i)] = wCentroid(lon, lat, w);
    sel = C.provIdx == i & C.young;
    if ~any(sel)
        sel = C.provIdx == i;
    end
    if any(sel)
        % Distance from each renewable point to each plant, averaged with weights (renewable-point weight × plant capacity)
        D = natHaversine(lon, lat, C.lon(sel)', C.lat(sel)');
        W = (w / sum(w)) * (C.mw(sel)' / sum(C.mw(sel)));
        T.dLocal(i) = sum(D(:) .* W(:)) * n.rail.detour;
    end
end
T.dLocal = max(T.dLocal, 50);

% UHV
U = rd('uhv_dc_cn.csv');
[~, U.fromIdx] = ismember(U.fromProv, names);
[~, U.toIdx] = ismember(U.toProv, names);
if any(U.fromIdx == 0 | U.toIdx == 0)
    error('natLoadInputs:uhv', 'UHV lines include unknown provinces.');
end

N.prov = T;
N.coal = C;
N.pts = R;
N.uhv = U;
N.dHub = natHaversine(T.reLon, T.reLat, T.coalLon', T.coalLat') * n.rail.detour;
N.names = names;
fprintf(['National inputs: %d provinces; %d coal plants, %.0f GW (commissioned in or after %d: %.0f GW); %d wind/PV representative sites; ', ...
    '%d UHV DC circuits; salt-cavern records for %d provinces.\n'], nP, nnz(C.provIdx > 0), sum(T.gwAll), n.coal.yearMin, ...
    sum(T.gwYoung), height(R), height(U), nnz(isfinite(T.saltTier)));
end

function [lo, la] = wCentroid(lon, lat, w)
% Weighted spherical center (weighted mean of 3D unit vectors, projected back onto the sphere)
w = w(:) / sum(w);
x = sum(w .* cosd(lat(:)) .* cosd(lon(:)));
y = sum(w .* cosd(lat(:)) .* sind(lon(:)));
z = sum(w .* sind(lat(:)));
lo = atan2d(y, x);
la = atan2d(z, hypot(x, y));
end
