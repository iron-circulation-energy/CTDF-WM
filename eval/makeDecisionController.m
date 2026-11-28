function ctrl = makeDecisionController(dec, name, model, lib, extra)
%MAKEDECISIONCONTROLLER Construct learning-method controllers using the validation-selected decision rule (shared by M1, M3, M4, and E5 component ablations).
%   dec: decision rule (the "decision-rule selection" block in runExperiments):
%     mode   'distributed', 'central', or 'centralCal' (centralized + training-year value calibration)
%     hold   Days to hold after selection; lambda risk weight; safeZ, baseId safe improvement anchored to a fixed baseline policy (gpiSelectCRN)
%     truth  TruthStore (for centralCal, shared by all models); w0 reference fixed policy (its training-year trajectories supply calibration states)
%     reg    containers.Map caching each model's CalibStore by extra.key to avoid repeated calibration
%   extra：K、riskMode（'ghm'/'stepwise'）、gammaEval、Tcap、terminalProj、key。
%   All learning methods use the same rule, with candidate values estimated using common random numbers (gpiSelectCRN).
if nargin < 5
    extra = struct();
end
if isfield(extra, 'terminalProj') && ~isempty(extra.terminalProj)
    model.cfg.useTerminalProj = logical(extra.terminalProj);
end
K = getf(extra, 'K', model.cfg.K);
riskMode = getf(extra, 'riskMode', 'ghm');
opts = struct('lambda', dec.lambda, 'K', K, 'holdDays', dec.hold, 'riskMode', riskMode, ...
    'gammaEval', getf(extra, 'gammaEval', 0.99), 'Tcap', getf(extra, 'Tcap', 200), ...
    'safeZ', getf(dec, 'safeZ', 0), 'baseId', getf(dec, 'baseId', []));
switch lower(dec.mode)
    case 'distributed'
        opts.mode = 'distributed';
    case 'central'
        opts.mode = 'central';
    case 'centralcal'
        opts.mode = 'central';
        key = getf(extra, 'key', name);
        if isfield(dec, 'reg') && ~isempty(dec.reg) && isKey(dec.reg, key)
            opts.calib = dec.reg(key);
        else
            ropt = struct('mode', riskMode, 'gammaEval', opts.gammaEval, 'Tcap', opts.Tcap);
            opts.calib = CalibStore(dec.truth, model, dec.w0, K, ropt);
            if isfield(dec, 'reg') && ~isempty(dec.reg)
                dec.reg(key) = opts.calib;
            end
        end
    otherwise
        error('makeDecisionController:mode', 'Unknown decision mode %s.', dec.mode);
end
ctrl = makeController('gpicrn', name, model, lib, opts);
if opts.safeZ ~= 0
    ctrl.cacheTag = sprintf('z%g', opts.safeZ);     % Distinguish episode caches by safe-improvement threshold to avoid reusing old episodes when z changes.
end
end

function v = getf(s, f, d)
if isfield(s, f) && ~isempty(s.(f))
    v = s.(f);
else
    v = d;
end
end
