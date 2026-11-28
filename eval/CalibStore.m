classdef CalibStore < handle
    %CALIBSTORE Value-calibration offset b_w (cached by circulating mass): b_w = Q^true_w − Q̄^mod_w.
    %   Q^true_w: value converted from candidate w's observed mean daily fixed-policy cost over training years (TruthStore, shared by all models);
    %   Q̄^mod_w: mean model estimate Q̃_w using common random numbers along reference-policy w0 trajectories in training years (4 years, one state every 15 days).
    %   Select argmax_w [Q̃_w(s) + b_w]: observed training-year outcomes determine each candidate's value level; the world model supplies only state-dependent relative advantages.
    %   Use training years only; no validation or test years.
    properties
        truth
        model
        w0
        K
        ropt
        map
        nStates
    end
    methods
        function obj = CalibStore(truth, model, w0, K, ropt)
            obj.truth = truth;
            obj.model = model;
            obj.w0 = w0;
            obj.K = K;
            obj.ropt = ropt;
            obj.map = containers.Map('KeyType', 'char', 'ValueType', 'any');
            obj.nStates = 0;
        end
        function b = offset(obj, c)
            key = sprintf('%.0f', c);
            if isKey(obj.map, key)
                b = obj.map(key);
                return;
            end
            tr = obj.truth;
            ctx = tr.ctx;
            p = ctx.p;
            lib = tr.lib;
            E0 = embeddingsFromIds(lib, lib.candidates);
            yrs = tr.years(round(linspace(1, numel(tr.years), min(4, numel(tr.years)))));
            rs = RandStream('twister', 'Seed', 9001);
            Qsum = zeros(size(E0, 2), 1);
            nS = 0;
            gam = 0.99;
            for y = yrs(:)'
                sp = makeEvalSpecs(p, y, tr.seed, {'normal'}, c);
                [seg, cap] = buildEvalSegment(ctx, tr.W, sp);
                env = IronRustEnv(ctx);
                env.reset(sp.seed, sp.c, sp.initSOC, struct('seg', seg, 'capSched', cap, 'initMode', 'deterministic'));
                for t = 1:sp.len
                    obs = env.getObs();
                    if t > sp.warmup && mod(t - sp.warmup, 15) == 1
                        rv = riskValueCRN(obj.model, obs.s, obs.c, E0, ctx, rs, obj.K, obj.ropt);
                        Qsum = Qsum + rv.Q(:);
                        gam = rv.gamma;
                        nS = nS + 1;
                    end
                    env.step(policyAct(obs, obj.w0, ctx));
                end
            end
            b = (tr.value(c, gam) - Qsum / max(nS, 1))';
            obj.nStates = nS;
            obj.map(key) = b;
        end
    end
end
