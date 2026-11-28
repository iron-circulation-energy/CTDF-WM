function [pv, over] = applyVariant(p, name, kind, level)
%APPLYVARIANT One-factor E6 sensitivity variants. After changing base parameters, call deriveParams to recalculate derived quantities.
%   name: 'roundtrip' (multiply actual round-trip efficiency by level: multiply discharge efficiency η^st and the reciprocal of charging electricity per unit iron h_Fe·κ/η^el + ε each by √level,
%         i.e., solve η^el from h_Fe·κ/η^el' + ε = (h_Fe·κ/η^el + ε)/√level; error if η^el' exceeds 0.99), 'kappa' (set κ to level), 'mode' (set all links to transport mode level,
%         keeping delays unchanged and changing only freight rates), 'distance' (multiply link lengths and delays by level; round delays to integers of at least 1 d),
%         'retrofit' (multiply retrofit investment fraction by level), 'carbon', 'h2' (set carbon/hydrogen prices to level through episode-specification overrides),
%         'transport' (multiply rail and water freight rates by level, for heatmaps).
%   Outputs pv (variant parameters) and over (episode-specification override fields, e.g., carbon, h2).

pv = p;
over = struct();
switch lower(name)
    case 'roundtrip'
        % Round-trip efficiency η = η^st·h_Fe/(h_Fe·κ/η^el + ε): assign √level to each end so every plant–station pair's actual efficiency is exactly level times baseline
        g = sqrt(level);
        pv.plant.etaSt = p.plant.etaSt * g;
        hk = p.iron.hFe * p.station.kappa(:);
        eRed = hk ./ p.station.etaEl(:) + p.station.epsAux(:);       % MWh/t, baseline charging electricity per unit iron
        den = eRed / g - p.station.epsAux(:);
        etaEl = hk ./ den;
        if any(den <= 0) || any(etaEl > 0.99) || any(pv.plant.etaSt(:) >= 1)
            error('applyVariant:roundtrip', 'Round-trip efficiency multiplier %.3g exceeds the physical efficiency limit at either end.', level);
        end
        pv.station.etaEl = reshape(etaEl, size(p.station.etaEl));
    case 'kappa'
        pv.station.kappa(:) = level;
    case 'mode'
        pv.net.lines(:, 4) = {level};
    case 'distance'
        for e = 1:size(p.net.lines, 1)
            pv.net.lines{e, 6} = p.net.lines{e, 6} * level;
            pv.net.lines{e, 5} = max(1, round(p.net.lines{e, 5} * level));
        end
    case 'retrofit'
        pv.plant.retrofitFrac = p.plant.retrofitFrac * level;
    case 'carbon'
        over.carbon = level;
    case 'h2'
        over.h2 = level;
    case 'transport'
        pv.transport.railCost = p.transport.railCost * level;
        pv.transport.waterCost = p.transport.waterCost * level;
    otherwise
        error('applyVariant:name', 'Unknown sensitivity factor %s.', name);
end
if ~strcmpi(kind, 'value') && ~strcmpi(kind, 'scale') && ~strcmpi(kind, 'mode')
    error('applyVariant:kind', 'Unknown value-selection method %s.', kind);
end
pv = deriveParams(pv);
end
