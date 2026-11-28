function d = natHaversine(lon1, lat1, lon2, lat2)
%NATHAVERSINE Great-circle distance (km, Earth radius 6371 km); compute elementwise on degree inputs using MATLAB implicit expansion.
a = sind((lat2 - lat1) / 2) .^ 2 + cosd(lat1) .* cosd(lat2) .* sind((lon2 - lon1) / 2) .^ 2;
d = 2 * 6371 * asin(sqrt(min(1, a)));
end
