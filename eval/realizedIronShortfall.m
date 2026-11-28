function r = realizedIronShortfall(obs, info, ctx)
%REALIZEDIRONSHORTFALL Current-day plant iron shortfall, independent of future forecasts.
% Allocate required discharge energy (after wind/solar and available backup) to plants by capacity share, subtract actual ammonia-fired generation,
% then compare with available iron after today's arrivals; safety stock can be used for discharge.
requiredMWh = max(ctx.shareP(:) * max(obs.fc.must(1), 0) - info.nh3ByPlant(:), 0);
r.requiredT = requiredMWh ./ (info.etaEff(:) * ctx.p.iron.hFe);
r.shortfallT = max(r.requiredT - max(info.availableFe(:), 0), 0);
r.safetyShortfallT = max(r.requiredT - max(info.availableFe(:) - ctx.p.plant.safetyFe(:), 0), 0);
r.shortfallMWh = r.shortfallT .* info.etaEff(:) * ctx.p.iron.hFe;
r.definition = 'Plant iron shortfall against the capacity share of required discharge, after arrivals and actual NH3; safety stock usable.';
end
