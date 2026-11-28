function model = stepwiseWM(ds, norm, ctx, lib, cfg, opts)
%STEPWISEWM M3 stepwise world model: the network architecture, training data, optimizer, and GPI are identical to M1;
%   only γ = 0 is used to train a one-step flow model (retaining only the first term), with the same total training-step budget as M1's γ curriculum.
%   For value estimation, riskValue's 'stepwise' mode samples T ~ Geometric(1 − γ_eval) and rolls out T steps,
%   applying the same terminal projection as M1 at each step to maintain feasibility (see riskValue/stepwiseRollout).
%   Inputs match trainCTDF; opts.seed and opts.tag are optional; opts.ckptFile (checkpoint for resuming training) is passed unchanged to trainCTDF via opts.
%   Output model: trainCTDF output plus model.kind = 'stepwise'.

if nargin < 6
    opts = struct();
end
cfg.stepsPerStage = cfg.stepsPerStage * numel(cfg.gammaStages);
cfg.useGammaCurriculum = false;
opts.gammaStages = 0;
if ~isfield(opts, 'tag')
    opts.tag = 'M3-stepwise';
end
if isfield(opts, 'gtVal')
    opts = rmfield(opts, 'gtVal');            % Do not compare the γ = 0 one-step model with ground-truth successor measures at each γ (evaluated separately in E4)
end
model = trainCTDF(ds, norm, ctx, lib, cfg, opts);   % Retain opts.ckptFile, if present, to support resumed training
model.kind = 'stepwise';
end
