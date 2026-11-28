function res = retirementForesight(ctx, wx, retro, opts)
%RETIREMENTFORESIGHT Limited-foresight retirement counterfactual: dispatch alternatives with rolling W-day foresight; otherwise identical to retirementCounterfactual.
%   res = retirementForesight(ctx, wx, retro, opts)
%   retirementCounterfactual dispatches alternatives with hourly perfect foresight (favoring alternatives), whereas the retrofit controller uses only conditional-expectation forecasts;
%   this function makes their information conditions symmetric. Use exactly the same bisection sequence as retirementCounterfactual (same Pmax, iteration count, and tolerances)
%   to determine alternative power, replacing evaluation-period dispatch at each power with storageDispatchRolling; pass the resulting P—(EUE, operating cost, curtailment, wind/solar energy)
%   as a cache to retirementCounterfactual, which computes annualized cost and retained asset value (unchanged calculation, with no further perfect-foresight dispatch).
%   opts fields: type (default p.retire.type), foresightDays (default p.retire.foresightDays; must be finite),
%             waterValueMult (skip tuning if supplied), vGrid (candidates, default p.retire.waterValueGrid),
%             Pref (reference power for tuning, default total retrofitted plant capacity; diagE1acct passes alternative power from perfect foresight).
%   Output res: all retirementCounterfactual fields plus foresight (days, vMult, vGrid, tuneCost, Pref).

p = ctx.p;
if nargin < 4
    opts = struct();
end
typ = getf(opts, 'type', p.retire.type);
sp = p.retire.(typ);
fd = getf(opts, 'foresightDays', getf(p.retire, 'foresightDays', 3));
if ~isfinite(fd)
    error('retirementForesight:days', 'The limited-foresight duration must be finite (use retirementCounterfactual for perfect foresight).');
end
Ppl = sum(p.plant.pmax);
Pmax = 3 * Ppl;
[wu, wt] = uniqueProfiles(wx);
vGrid = getf(opts, 'vGrid', getf(p.retire, 'waterValueGrid', [0.5, 0.8, 1, 1.2, 1.5, 2, 3]));
vMult = getf(opts, 'waterValueMult', []);
Pref = getf(opts, 'Pref', Ppl);
cst = nan(size(vGrid));
if isempty(vMult)
    for g = 1:numel(vGrid)
        cst(g) = 0;
        for m = 1:numel(wu)
            rg = storageDispatchRolling(wu{m}, Pref, sp, p, fd, vGrid(g));
            cst(g) = cst(g) + wt(m) * rg.op;
        end
    end
    [~, gb] = min(cst);
    vMult = vGrid(gb);
end
cache = struct('P', [], 'eue', [], 'op', [], 'cur', [], 'RE', []);
eueTolerance = max(retro.eueMWh * p.retire.eueTol, p.exp.eueAbsTol);
eueT = retro.eueMWh + eueTolerance;
% Same bisection sequence as retirementCounterfactual
[r0, cache] = evalP(0, cache);
if r0.eue > eueT
    [rM, cache] = evalP(Pmax, cache);
    if rM.eue <= eueT
        lo = 0;
        hi = Pmax;
        for it = 1:p.retire.bisectIter
            mid = 0.5 * (lo + hi);
            [rm, cache] = evalP(mid, cache);
            if rm.eue <= eueT
                hi = mid;
            else
                lo = mid;
            end
        end
    end
end
res = retirementCounterfactual(ctx, wx, retro, struct('type', typ, 'cache', cache));
res.foresight = struct('days', fd, 'vMult', vMult, 'vGrid', vGrid, 'tuneCost', cst, 'Pref', Pref);
res.informationBoundary = sprintf(['Replacement dispatched with rolling %g-day foresight (storage value %.2f x backup ', ...
    'fuel-and-carbon cost, tuned in-sample); retrofit under realised control.'], fd, vMult);

    function [out, cache] = evalP(P, cache)
        hit = find(abs(cache.P - P) <= 1e-9 * max(1, P), 1);
        if ~isempty(hit)
            out = struct('eue', cache.eue(hit), 'op', cache.op(hit), 'cur', cache.cur(hit), 'RE', cache.RE(hit));
            return;
        end
        out = struct('eue', 0, 'op', 0, 'cur', 0, 'RE', 0);
        for m = 1:numel(wu)
            if P > 0
                o1 = storageDispatchRolling(wu{m}, P, sp, p, fd, vMult);
            else
                o1 = storageDispatchLP(wu{m}, P, sp, p);     % Without storage, both accounting conventions coincide
            end
            out.eue = out.eue + wt(m) * o1.eue;
            out.op = out.op + wt(m) * o1.op;
            out.cur = out.cur + wt(m) * o1.cur;
            out.RE = out.RE + wt(m) * o1.RE;
        end
        cache.P(end + 1) = P;
        cache.eue(end + 1) = out.eue;
        cache.op(end + 1) = out.op;
        cache.cur(end + 1) = out.cur;
        cache.RE(end + 1) = out.RE;
    end
end

function [wu, wt] = uniqueProfiles(wx)
% Merge evaluation periods with identical hourly wind/solar, load, and carbon prices (different seeds share a weather year); wt is the repetition count
wu = {};
wt = [];
for m = 1:numel(wx)
    hit = 0;
    for q = 1:numel(wu)
        if isequal(wu{q}.RE, wx{m}.RE) && isequal(wu{q}.D, wx{m}.D) && isequal(wu{q}.carbon, wx{m}.carbon)
            hit = q;
            break;
        end
    end
    if hit
        wt(hit) = wt(hit) + 1;
    else
        wu{end + 1} = wx{m}; %#ok<AGROW>
        wt(end + 1) = 1; %#ok<AGROW>
    end
end
end

function v = getf(s, f, d)
if isfield(s, f) && ~isempty(s.(f))
    v = s.(f);
else
    v = d;
end
end
