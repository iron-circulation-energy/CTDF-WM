function [seg, capSched] = injectExtremes(seg, ext, p, topo)
%INJECTEXTREMES Inject extreme events into weather segments and generate time-varying capacity schedules.
%   ext fields: type ('none', 'drought', 'outage', 'stationOut'; may be a cell array combining events),
%             start (start day within segment), days (duration), lines (interrupted link IDs), stations (failed reduction-station IDs).
%   'drought'    Force low-wind/solar state for days consecutive days and recalculate daily energy from original AR residuals;
%   'surplus'    Force surplus state for days consecutive days (for full-network environment checks);
%   'outage'     Set link capacity F̄_e(k) to zero;
%   'stationOut' Set reduction-station availability ρ̄_j(k) to zero.
%   Recompute seg.F after injection so the forecaster sees low wind/solar only after the event begins (the event itself is unforeseeable).
%   Output capSched: Fcap (nE×N, t/d), rhoAvail (nR×N, 0–1).

N = numel(seg.EW);
capSched.Fcap = repmat(topo.Fcap(:), 1, N);
capSched.rhoAvail = ones(topo.nR, N);
if nargin < 2 || isempty(ext)
    return;
end
if ~iscell(ext)
    ext = {ext};
end
changed = false;
for m = 1:numel(ext)
    e = ext{m};
    if ~isfield(e, 'type') || strcmpi(e.type, 'none')
        continue;
    end
    dd = e.start:min(N, e.start + e.days - 1);
    switch lower(e.type)
        case {'drought', 'surplus'}
            if strcmpi(e.type, 'drought')
                seg.reg(dd) = 2;
            else
                seg.reg(dd) = 3;
            end
            [EW, ES, EL] = weatherEnergies(seg.reg(dd), seg.eW(dd), seg.eS(dd), seg.eL(dd), seg.doy(dd), p);
            seg.EW(dd) = EW;
            seg.ES(dd) = ES;
            seg.EL(dd) = EL;
            changed = true;
        case 'outage'
            capSched.Fcap(e.lines, dd) = 0;
        case 'stationout'
            capSched.rhoAvail(e.stations, dd) = 0;
        otherwise
            error('injectExtremes:type', 'Unknown extreme-event type %s.', e.type);
    end
end
if changed || ~isfield(seg, 'F')
    seg.F = forecaster(seg, p);
end
end
