function [R, T] = evalEpisodes(ctx, W, specs, ctrl, useParfor, epDir)
%EVALEPISODES Run evaluation episodes in batches, optionally with parfor (independent random streams per episode, reproducible results).
%   Output R: 1×N struct array (runEpisode outputs); T: metrics summary table, one row per episode, containing year, seed, scenario, and all metrics,
%   for statsUtils to calculate means, standard deviations, 95% confidence intervals, and tests paired by (year, seed, scenario).
%   If omitted or empty, useParfor defaults to p.data.useParfor.
%   epDir (optional per-episode cache directory for resuming): save each runEpisode output in one .mat file, named from the controller name and episode-description
%   fields (year, seed, scenario, d0, len, warmup, c, initSOC, keepTrace, plus carbon, h2); directly read an existing file if its
%   controller name and episode description match; otherwise run and save. Same-name controllers in one directory must be identical (E6 variants share controller names;
%   λ and MPC tuning do not use this cache).

if nargin < 5 || isempty(useParfor)
    useParfor = ctx.p.data.useParfor;
end
if nargin < 6
    epDir = '';
end
if ~isempty(epDir) && ~exist(epDir, 'dir')
    mkdir(epDir);
end
N = numel(specs);
Rc = cell(1, N);
useP = useParfor && N > 1 && ~isempty(ver('parallel')) && license('test', 'Distrib_Computing_Toolbox');
if any(strcmpi(ctrl.type,{'gpi','stepwise','gpicrn'}))
    useP = false; % one client owns the single GPU; samples/candidates already batched
end
workers=inf;
if isfield(ctx.p,'runtime'), workers=ctx.p.runtime.cpuWorkers; end
if useP
    parfor (m = 1:N, workers)
        Rc{m} = cachedEpisode(ctx, W, specs(m), ctrl, epDir);
    end
else
    for m = 1:N
        Rc{m} = cachedEpisode(ctx, W, specs(m), ctrl, epDir);
    end
end
R = [Rc{:}];
T = metricsTable(R);
end

function out = cachedEpisode(ctx, W, spec, ctrl, epDir)
% Single evaluation episode (with per-episode cache). Read, run, and save in a local function to satisfy parfor transparency requirements
% (save/load cannot be called directly in a parfor body); write to a temporary file before renaming, so interruptions do not leave corrupt episode files.
if isempty(epDir)
    out = runEpisode(ctx, W, spec, ctrl);
    return;
end
tag = '';
if isfield(ctrl, 'cacheTag') && ~isempty(ctrl.cacheTag)
    tag = ['_', ctrl.cacheTag];
end
f = fullfile(epDir, [episodeFileName(ctrl.name, spec), tag, '.mat']);
if isfile(f)
    try
        L = load(f, 'out');
        if strcmp(L.out.ctrlName, ctrl.name) && isequaln(L.out.spec, spec) && isfield(L.out, 'daily')
            out = L.out;
            return;
        end
    catch
        % Corrupt file: rerun and overwrite.
    end
end
out = runEpisode(ctx, W, spec, ctrl);
tmp = [tempname(epDir), '.mat'];
save(tmp, 'out');
movefile(tmp, f, 'f');
end

function nm = episodeFileName(name, sp)
% Episode-cache filename (without extension): concatenate controller name and episode fields in order; format numbers as '%.10g', then replace decimal points and minus signs with
% p and m and remove positive exponent signs; replace nonalphanumeric characters in names with underscores, leaving only letters, digits, and underscores.
tr = isfield(sp, 'keepTrace') && ~isempty(sp.keepTrace) && logical(sp.keepTrace(1));
nm = sprintf('%s_y%s_s%s_%s_d%s_L%s_w%s_c%s_soc%s_tr%d', safeName(name), numTag(sp.year), numTag(sp.seed), ...
    safeName(sp.scenario), numTag(sp.d0), numTag(sp.len), numTag(sp.warmup), numTag(sp.c), numTag(sp.initSOC), tr);
if isfield(sp, 'carbon') && ~isempty(sp.carbon)
    nm = [nm, '_co2', numTag(sp.carbon)];
end
if isfield(sp, 'h2') && ~isempty(sp.h2)
    nm = [nm, '_h2', numTag(sp.h2)];
end
end

function s = numTag(v)
s = strjoin(arrayfun(@(a) sprintf('%.10g', a), double(v(:)'), 'UniformOutput', false), '_');
s = strrep(strrep(strrep(s, '.', 'p'), '-', 'm'), '+', '');
end

function s = safeName(s)
s = regexprep(char(s), '[^A-Za-z0-9]', '_');
end

function T = metricsTable(R)
N = numel(R);
year = zeros(N, 1);
seed = zeros(N, 1);
scen = cell(N, 1);
c = zeros(N, 1);
names = {'pF', 'pShed', 'shedMWh', 'curRate', 'curMWh', 'rustBlockMWh', 'cost', 'decTime', 'localFe', ...
    'forecastExposure','safetyExposure','ironShortfallMWh','localForecastFe','eventForecastExposure', ...
    'localOx', 'localRB', 'loadMWh', 'REMWh', 'maxConsRel', 'trunc', 'events', 'eventShed', 'eventF', 'mpcTime', ...
    'injectedShedMWh','injectedAnyShed','injectedSafeDays','followupShedMWh','followupAnyShed', ...
    'injectedWarningLeadDays','injectedComplete','followupComplete'};
V = zeros(N, numel(names));
for m = 1:N
    year(m) = R(m).spec.year;
    seed(m) = R(m).spec.seed;
    scen{m} = R(m).spec.scenario;
    c(m) = R(m).spec.c;
    for q = 1:numel(names)
        V(m, q) = R(m).metrics.(names{q});
    end
end
T = [table(year, seed, scen, c, 'VariableNames', {'year', 'seed', 'scenario', 'c'}), ...
    array2table(V, 'VariableNames', names)];
T.method = repmat({R(1).ctrlName}, N, 1);
end
