function ctrl = makeController(type, name, varargin)
%MAKECONTROLLER Construct an evaluation controller.
%   ctrl = makeController('fixed', name, w)
%       Fixed joint policy π_w (M0 reference policy, baseline inventory policy for critical circulating mass, etc.).
%   ctrl = makeController('gpi', name, model, lib, opts)
%       Risk-aware GPI based on the geometric-horizon model: M1 CTDF-WM, M4 unconstrained TD-Flow, and E5 single-component ablation models.
%       opts fields: lambda (default model.cfg.lambda), K (default model.cfg.K), mode ('central'/'distributed',
%       default model.cfg.gpiMode), terminalProj (logical, defaults to model.cfg.useTerminalProj; false for the E5 ablation measuring terminal-projection contribution).
%   ctrl = makeController('stepwise', name, model, lib, opts)
%       M3 stepwise world model: roll out a one-step model for T ~ Geometric(1 − γ_eval) steps (capped at Tcap), otherwise identical to M1.
%       opts fields: lambda, K, gammaEval (default 0.99), Tcap, mode.
%   ctrl = makeController('mpc', name, mpcData)
%       M2 stochastic MPC (output of mpcSetup).
%   Output ctrl: type, name, and fields required by each type.

ctrl.type = lower(type);
ctrl.name = name;
switch ctrl.type
    case 'fixed'
        ctrl.w = varargin{1};
    case {'gpi', 'stepwise'}
        model = varargin{1};
        ctrl.lib = varargin{2};
        opts = struct();
        if numel(varargin) >= 3
            opts = varargin{3};
        end
        if isfield(opts, 'terminalProj') && ~isempty(opts.terminalProj)
            model.cfg.useTerminalProj = logical(opts.terminalProj);
        end
        ctrl.model = model;
        ctrl.lambda = getf(opts, 'lambda', model.cfg.lambda);
        ctrl.K = getf(opts, 'K', model.cfg.K);
        ctrl.mode = getf(opts, 'mode', model.cfg.gpiMode);
        ctrl.gammaEval = getf(opts, 'gammaEval', 0.99);
        ctrl.Tcap = getf(opts, 'Tcap', 200);
    case 'gpicrn'
        % Risk-aware GPI, estimating candidate values with common random numbers (gpiSelectCRN). opts: mode ('central'/'distributed'), lambda, K,
        % holdDays (days to retain a selected policy, default 1), calib (CalibStore for centralized value calibration, absent by default), offset (fixed offset),
        % riskMode ('ghm'/'stepwise'), gammaEval, Tcap, terminalProj (E5 terminal-projection ablation),
        % safeZ and baseId (safe improvement anchored to the baseline fixed policy; see gpiSelectCRN).
        model = varargin{1};
        ctrl.lib = varargin{2};
        opts = struct();
        if numel(varargin) >= 3
            opts = varargin{3};
        end
        if isfield(opts, 'terminalProj') && ~isempty(opts.terminalProj)
            model.cfg.useTerminalProj = logical(opts.terminalProj);
        end
        ctrl.model = model;
        ctrl.mode = getf(opts, 'mode', 'central');
        ctrl.lambda = getf(opts, 'lambda', model.cfg.lambda);
        ctrl.K = getf(opts, 'K', model.cfg.K);
        ctrl.holdDays = getf(opts, 'holdDays', 1);
        ctrl.offset = getf(opts, 'offset', []);
        ctrl.calib = getf(opts, 'calib', []);
        ctrl.riskMode = getf(opts, 'riskMode', 'ghm');
        ctrl.gammaEval = getf(opts, 'gammaEval', 0.99);
        ctrl.Tcap = getf(opts, 'Tcap', 200);
        ctrl.safeZ = getf(opts, 'safeZ', 0);
        ctrl.baseId = getf(opts, 'baseId', []);
    case 'mpc'
        ctrl.mpc = varargin{1};
    otherwise
        error('makeController:type', 'Unknown controller type %s.', type);
end
end

function v = getf(s, f, d)
if isfield(s, f) && ~isempty(s.(f))
    v = s.(f);
else
    v = d;
end
end
