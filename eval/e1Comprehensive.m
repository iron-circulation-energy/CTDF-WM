function A = e1Comprehensive(res, p, Phi, retro)
%E1COMPREHENSIVE Comprehensive retrofit-versus-retirement accounting: add previously omitted costs and benefits item by item to the social-cost comparison in retirementCounterfactual.
%   A = e1Comprehensive(res, p, Phi, retro)
%   res    Output of retirementCounterfactual (RV, Aretro, Aret, P, detail, curRateRet, etc.)
%   p      Parameters (p.retire.acct contains this function's values and sources)
%   Phi    Mean circulating iron throughput (t/d, ctx.stats.Phi)
%   retro  Retrofit evaluation-period aggregates (curMWh, REMWh, evalDays)
%
%   Principle: any benefit credited to retrofit is also credited symmetrically to alternatives that can obtain it; report social-cost and investor perspectives separately;
%   original construction investment has already occurred under both choices and is a sunk cost, excluded from social-cost comparisons; report its continued-use portion only in the lifecycle perspective.
%   Each item gives a correction Δ to the annual cost difference (CNY/year, positive favors retrofit) and a retained-asset-value correction discounted over a common accounting period.
%   Categories:
%     Core        Deferred demolition costs, new grid connections (alternatives and reduction-station loads treated symmetrically), lifetime-extension retrofit investment;
%     Cost pathway    2030 electrolyzer and reduction-plant investment (adjust both routes);
%     Process scenario    Alternative reduction hydrogen requirement (kappaAlt, default conservative non-recycling value 1.61), with electrolyzers scaled proportionally at fixed reduction capacity;
%     Design scenario    Hydrogen buffer storage allows reduction plants to be sized to mean throughput (not simulated in the closed loop);
%     Byproduct scenario  Surplus-period hydrogen sales, electrolytic oxygen byproduct, waste-heat supply, and synchronous-unit rotational inertia;
%     Investor      Capacity payments for retained units, avoided book-value write-offs (excluded from social-cost totals);
%     Lifecycle    Unrecovered original investment that continues serving through retrofit (excluded from social-cost totals).
%   Output A: items (itemized table), summary (totals by accounting perspective and accounting periods), breakEven (electrolyzer investment breakeven point), owner, lifecycle.
if ~isfield(res, 'type') || isempty(res.type)
    res.type = p.retire.type;                       % Default alternative type comes from parameter settings.
end

a = p.retire.acct;
r = p.retire.discount;
crf = @(N) capitalFactor(r, N);
kW = 1e3;
Ppl = sum(p.plant.pmax);
d = res.detail;
Nrem = d.Nrem;
af = d.annuityFactor;
yr = d.yrScale;
lifeRetro = d.remainingLifeByPlant(:);
Prep = res.P;
ann = @(cap, life) cap * (crf(life) + p.retire.opexFrac);
eRedNom = p.iron.hFe * p.station.kappa(:) ./ p.station.etaEl(:) + p.station.epsAux(:);
elShare = (p.station.kappa(:) ./ p.station.etaEl(:)) * p.iron.hFe ./ eRedNom;
elMW = sum(p.station.pRedMax(:) .* elShare);
etaEl = p.station.etaEl(1);
h2PerTFe = a.h2PerTFe;                               % t H2 / t Fe (stoichiometric requirement 54.1 kg)
eOutFe = p.plant.etaSt(1) * p.iron.hFe;              % MWh_e / t Fe (discharge side, based on steam-turbine cycle efficiency, conservative)
dA0 = (res.Aret.capex + res.Aret.fixedOM + res.Aret.op) - (res.Aretro.capex + res.Aretro.fixedOM + res.Aretro.op);

rows = {};
add = @(cat, name, dA, note) {cat, name, dA, note};

% ---- Core: defer demolition costs (paid immediately upon retirement; paid at the end of extended service under retrofit) ----
D0 = a.decomPerKw * Ppl * kW;
Tend = mean(lifeRetro) + a.lifeExt;
rows(end + 1, :) = add('核心', '拆除费用推迟', D0 * crf(Nrem) * (1 - (1 + r) ^ (-Tend)), ...
    sprintf('%.0f 元/kW（RFF 2017 均值 117 美元/kW）', a.decomPerKw));
% ---- Core: new connections (symmetric treatment of both routes). Retrofit discharge reuses the plant's existing connection and site, but station electrolysis and reduction loads require new connections;
%      the alternative shares one new connection for charging and discharging (capacity equals power P) ----
Pst = sum(p.station.pRedMax(:));
rows(end + 1, :) = add('核心', '新建并网接入（双方对称）', ann(a.gridPerKw * Prep * kW, p.retire.lifeRep) ...
    - ann(a.gridPerKw * Pst * kW, p.station.life), ...
    sprintf('%.0f 元/kW；替代方案 %.0f MW，还原站负荷 %.0f MW', a.gridPerKw, Prep, Pst));
% ---- Core: lifetime-extension retrofit investment (extend life by lifeExt years under low-utilization operation) ----
rows(end + 1, :) = add('核心', '延寿改造投资', -ann(a.lifeExtCapexFrac * p.plant.newCapex * Ppl * kW, a.lifeExt), ...
    sprintf('新建造价的 %.0f%%，延寿 %d 年', 100 * a.lifeExtCapexFrac, a.lifeExt));

% ---- Core: fixed O&M for retained units (ceases after retirement; alternative O&M is already included through opexFrac) ----
fomFrac = 0;
if isfield(a, 'coalFixedOMFrac') && ~isempty(a.coalFixedOMFrac)
    fomFrac = a.coalFixedOMFrac;
end
coalFOM = fomFrac * p.plant.newCapex * Ppl * kW;
rows(end + 1, :) = add('核心', '保留机组固定运维', -coalFOM, ...
    sprintf('新建造价的 %.1f%%/年（%.0f 元/kW·年），与替代方案运维口径一致', 100 * fomFrac, fomFrac * p.plant.newCapex));

% ---- Core: remove curtailment penalties (dispatch-preference terms, not actual costs; originally included in operating costs on both sides) ----
curRetroY = retro.curMWh * yr;
curRetY = res.curRateRet * retro.REMWh * yr;
rows(end + 1, :) = add('核心', '剔除弃电惩罚', -p.cost.piCur * (curRetY - curRetroY), ...
    sprintf('%.0f 元/MWh 的调度偏好项不计入经济性比较', p.cost.piCur));
% ---- Core: interregional energy transfer for the alternative (wind/solar in the west, charging or discharging energy delivered to central China via UHV; retrofit performs the same transfer by transporting iron) ----
uhvCap = 0;
if isfield(a, 'uhvKm') && ~isempty(a.uhvKm)
    uhvCap = a.uhvCapexPerKwKm * a.uhvKm * Prep * kW;
    rows(end + 1, :) = add('核心', '替代方案跨区域特高压输能', ...
        uhvCap * (crf(a.uhvLife) + p.retire.opexFrac), ...
        sprintf('%.0f km，%.2f 元/(kW·km)，按替代功率 %.0f MW 配置', a.uhvKm, a.uhvCapexPerKwKm, Prep));
end
% ---- Transport accounting: price rail freight at marginal operating cost (rail construction investment is sunk, applying the same principle as original plant investment) ----
railItem = 0;
if isfield(retro, 'railCost') && isfield(a, 'railMarginalFrac') && ~isempty(a.railMarginalFrac)
    railItem = (1 - a.railMarginalFrac) * retro.railCost * yr;
    rows(end + 1, :) = add('运输口径', '铁路按边际运营成本计价', railItem, ...
        sprintf('边际运营成本占运价 %.0f%%；铁路运费 %.2f 亿元/年', 100 * a.railMarginalFrac, retro.railCost * yr / 1e8));
end

% ---- Cost pathway: 2030 electrolyzer and reduction-plant investment (adjust both routes) ----
saveRetro = ann(d.capexEl * (1 - a.fEl2030) + d.capexRed * (1 - a.fRed2030), p.station.life);
elPartRep = 0;
if isfield(p.retire, res.type) && isfield(p.retire.(res.type), 'capexP') && strcmpi(res.type, 'h2')
    elPartRep = p.station.capexElPerKw / p.retire.h2.capexP;   % Electrolyzer share of power-capacity investment in the hydrogen alternative
end
saveRep = ann(d.capexRepP * elPartRep * (1 - a.fEl2030), p.retire.lifeRep);
rows(end + 1, :) = add('成本路径', '2030 年电解与还原投资', saveRetro - saveRep, ...
    sprintf('电解槽 ×%.2f、还原厂 ×%.2f，替代方案电解部分同步调整', a.fEl2030, a.fRed2030));

% ---- Cost pathway: 2030 carbon price (credit reduced backup coal generation under retrofit at the carbon-price increment; infer backup energy differences from operating-cost differences, excluding ammonia co-firing and unit variable costs, conservatively) ----
carbonItem = 0;
if isfield(a, 'carbon2030') && ~isempty(a.carbon2030) && isfield(retro, 'opOnly')
    cBase = mean(p.weather.carbonRange);
    cBkBase = p.backup.fuelCost + p.backup.ef * cBase;
    bkRetY = res.Aret.op - p.cost.piCur * res.curRateRet * retro.REMWh * yr - p.cost.piShed * res.eue * yr;
    dBkMWh = max(0, (bkRetY - retro.opOnly * yr) / cBkBase);
    carbonItem = (a.carbon2030 - cBase) * p.backup.ef * dBkMWh;
    rows(end + 1, :) = add('成本路径', '2030 年碳价', carbonItem, ...
        sprintf('碳价 %.0f → %.0f 元/tCO2，改造少用备用电量约 %.2f TWh/年', cBase, a.carbon2030, dBkMWh / 1e6));
end

% ---- Process scenario: alternative reduction hydrogen requirement κ (kappaAlt; baseline 1.04 uses off-gas recycling, 1.61 is conservative without recycling, stoichiometric value approximately 0.88) ----
%      Required electrolyzer capacity scales with κ at fixed reduction capacity; the alternative is unaffected. Count investment only, excluding changes in electricity use (charging mostly uses surplus wind/solar),
%      and do not rerun closed-loop operations at this κ.
kap0 = p.station.kappa(1);
kapA = kap0;
if isfield(a, 'kappaAlt') && ~isempty(a.kappaAlt)
    kapA = a.kappaAlt;
end
kapItem = ann(d.capexEl * (1 - kapA / kap0), p.station.life);
rows(end + 1, :) = add('工艺情景', sprintf('还原氢耗 %.2f', kapA), kapItem, ...
    sprintf('κ %.2f → %.2f MWh_H2/MWh_Fe，化学计量 %.2f；电解槽按同一还原能力等比例变化', kap0, kapA, ...
    h2PerTFe * 33.33 / p.iron.hFe));

% ---- Design scenario: hydrogen buffer storage allows reduction plants to be sized to mean throughput ----
rhoMax = sum(p.station.rhoMax);
rhoNew = min(rhoMax, a.bufPeak * Phi);
capRedNew = d.capexRed * rhoNew / rhoMax;
h2Day = elMW * 24 * etaEl;                           % MWh_H2/d (electrolyzer at full power)
bufCost = a.bufDays * h2Day * kW * p.retire.h2.capexE;
rows(end + 1, :) = add('设计情景', '储氢缓冲与还原厂按平均通量配置', ann(d.capexRed - capRedNew - bufCost, p.station.life), ...
    sprintf('还原能力 %.0f → %.0f t/d，缓冲 %d 天电解满发氢量（盐穴）', rhoMax, rhoNew, a.bufDays));

% ---- Design scenario: salt-cavern cushion gas (hydrogen-alternative storage requires one-time hydrogen production and cushion-gas filling; omit if already included in the cavern unit cost) ----
if strcmpi(res.type, 'h2') && isfield(a, 'cushionFrac') && ~isempty(a.cushionFrac)
    cushT = a.cushionFrac * res.Ecap / 33.33;                % t H2 (Ecap is working gas in MWh_H2)
    rows(end + 1, :) = add('设计情景', '盐穴垫底气', ann(cushT * 1e3 * a.h2Price, p.retire.lifeRep) - ...
        cushT * 1e3 * a.h2Price * p.retire.opexFrac, ...
        sprintf('垫底气与工作气之比 %.2f，按 %.0f 元/kg 充注', a.cushionFrac, a.h2Price));
end

% ---- Byproduct scenarios (symmetric treatment of both routes) ----
curRetro = retro.curMWh * yr;
curRet = res.curRateRet * retro.REMWh * yr;
selRetro = min(curRetro, elMW * 8760 * a.idleFrac);
elRep = 0;
if strcmpi(res.type, 'h2')
    elRep = Prep;
end
selRep = min(curRet, elRep * 8760 * a.idleFrac);
toH2 = @(mwh) mwh * etaEl / 33.33;                   % t H2
rows(end + 1, :) = add('副产品情景', '富余时段售氢', (toH2(selRetro) - toH2(selRep)) * 1e3 * a.h2Price, ...
    sprintf('%.0f 元/kg，电解槽闲置可用比例 %.1f', a.h2Price, a.idleFrac));
h2Retro = Phi * 365 * h2PerTFe;                      % t H2/year (for reduction)
h2Rep = Phi * 365 * eOutFe / max(p.retire.h2.etaDischarge, eps) / 33.33;   % Hydrogen required by the alternative to deliver the same electricity (t/year)
if ~strcmpi(res.type, 'h2')
    h2Rep = 0;
end
rows(end + 1, :) = add('副产品情景', '电解副产氧气', 8 * (h2Retro - h2Rep) * a.o2Price, ...
    sprintf('%.0f 元/t，需有就近用户', a.o2Price));
heat = @(h2t) h2t * 33.33 / etaEl * (1 - etaEl) * a.heatUse * a.heatPrice;
rows(end + 1, :) = add('副产品情景', '电解余热供热', heat(h2Retro) - heat(h2Rep), ...
    sprintf('可利用比例 %.1f，%.0f 元/MWh_th', a.heatUse, a.heatPrice));
syncRep = 0;
if strcmpi(res.type, 'h2')
    syncRep = Prep;
end
rows(end + 1, :) = add('副产品情景', '同步机组转动惯量', (Ppl - syncRep) * kW * a.inertiaPerKwYr, ...
    sprintf('%.0f 元/kW·年（情景）', a.inertiaPerKwYr));

% ---- Policy scenario: renewable-energy consumption obligation (the retirement scenario covers its lower wind/solar consumption with green certificates) ----
if isfield(a, 'gecPrice') && ~isempty(a.gecPrice)
    rows(end + 1, :) = add('政策情景', '消纳责任权重履约（绿证）', a.gecPrice * (res.curRateRet * retro.REMWh - retro.curMWh) * yr, ...
        sprintf('%.0f 元/MWh', a.gecPrice));
end
% ---- Sensitivity (excluded from totals): hydrogen turbines reuse grid connections at the retired plant site ----
rows(end + 1, :) = add('敏感性', '替代方案复用原址并网接入', -ann(a.gridPerKw * Prep * kW, p.retire.lifeRep), ...
    '替代方案不新建接入时对改造的影响，只作敏感性报告');

items = cell2table(rows, 'VariableNames', {'category', 'item', 'dAnnual', 'basis'});
items.dRV = items.dAnnual * af;
sumCat = @(c) sum(items.dAnnual(ismember(items.category, c)));
S.base = dA0;
S.core = dA0 + sumCat({'核心'});
S.core2030 = S.core + sumCat({'成本路径'});
S.design2030 = S.core2030 + sumCat({'设计情景'});
S.all2030 = S.design2030 + sumCat({'副产品情景'});
S.coreToday_design = S.core + sumCat({'设计情景'});
S.allToday = S.core + sumCat({'设计情景', '副产品情景'});
S.kappaToday = S.core + kapItem;                                 % Core + process (current costs)
S.kappa2030 = S.design2030 + a.fEl2030 * kapItem;                % Core + 2030 + design + process (κ-related savings shrink proportionally as electrolyzer costs fall)
S.all2030kappa = S.all2030 + a.fEl2030 * kapItem;
S.coreRail = S.core + railItem;                                  % Core + marginal rail cost (current costs)
S.all2030Rail = S.all2030 + railItem;
S.all2030RailPolicy = S.all2030Rail + sumCat({'政策情景'});     % Add the renewable-energy consumption obligation.
% Breakeven: marginal rail-cost fraction that makes the annual cost difference zero under the most favorable accounting perspective (negative at or above this fraction, positive below).
S.railFracBreakEven = NaN;
if isfield(retro, 'railCost') && retro.railCost > 0
    base0 = S.all2030RailPolicy - railItem;
    S.railFracBreakEven = 1 + base0 / (retro.railCost * yr);
end                            % Core + design + byproducts + marginal rail cost (2030 costs)
Nlong = min([min(lifeRetro) + a.lifeExt, p.station.life, p.retire.lifeRep]);
S.Nrem = Nrem;
S.Nlong = Nlong;
fn = fieldnames(S);
for k = 1:numel(fn)
    if ~any(strcmp(fn{k}, {'Nrem', 'Nlong'}))
        S.(['RV_' fn{k}]) = S.(fn{k}) * af;
        S.(['RVlong_' fn{k}]) = S.(fn{k}) / crf(Nlong);
    end
end

% ---- Breakeven: how far must electrolyzer unit investment fall simultaneously on both routes for the annual cost difference to reach zero (other assumptions follow each accounting perspective)? ----
%      ΔA(f) = ΔA(f_0) + (f_0 − f)·g, where g is the contribution of electrolyzer investment (at unit-investment fraction 1) to the annual cost difference between retrofit and the alternative.
gEl = ann(d.capexEl, p.station.life) - ann(d.capexRepP * elPartRep, p.retire.lifeRep);
gElK = ann(d.capexEl * kapA / kap0, p.station.life) - ann(d.capexRepP * elPartRep, p.retire.lifeRep);
be = @(dA, f0, g) f0 + dA / g;
B.gEl = gEl;
B.fEl_core = be(S.core, 1, gEl);                      % Electrolyzer investment as a fraction of current investment
B.fEl_design2030 = be(S.design2030 - ann(d.capexEl * (1 - a.fEl2030), p.station.life) ...
    + ann(d.capexRepP * elPartRep * (1 - a.fEl2030), p.retire.lifeRep), 1, gEl);   % Change only electrolyzer costs; otherwise use 2030 + design assumptions.
B.fEl_kappa2030 = be(S.kappa2030 - (ann(d.capexEl * kapA / kap0 * (1 - a.fEl2030), p.station.life) ...
    - ann(d.capexRepP * elPartRep * (1 - a.fEl2030), p.retire.lifeRep)), 1, gElK);
B.perKw_core = B.fEl_core * p.station.capexElPerKw;
B.perKw_design2030 = B.fEl_design2030 * p.station.capexElPerKw;
B.perKw_kappa2030 = B.fEl_kappa2030 * p.station.capexElPerKw;
B.note = ['f 为两条路线电解槽单位投资相对当前（' sprintf('%.0f', p.station.capexElPerKw) ' 元/kW）的比例；', ...
    'f ≤ 0 表示仅靠电解槽降价不能使成本差为零。design2030 与 kappa2030 口径中还原厂按 2030 年成本。'];

% ---- Investor perspective (plant owner; excluded from social-cost totals) ----
yrsServe = mean(lifeRetro) + a.lifeExt;
pvYrs = (1 - (1 + r) ^ (-yrsServe)) / r;
O.capacityRevenuePV = a.capPrice * Ppl * kW * pvYrs;
O.retrofitPlantCapex = d.capexRetro + a.lifeExtCapexFrac * p.plant.newCapex * Ppl * kW;
O.decomRetire = D0;
O.decomRetrofitPV = D0 * (1 + r) ^ (-yrsServe);
O.fixedOMPV = coalFOM * pvYrs;
O.netOwnerRetrofitMinusRetire = O.capacityRevenuePV - O.retrofitPlantCapex - O.fixedOMPV - O.decomRetrofitPV + O.decomRetire;
O.avoidedWriteOff = d.book;
O.note = '电厂业主只承担机组改造与延寿；充能侧（电解、还原、铁粉）由独立主体投资并按服务收费，不计入业主。';

% ---- Full lifecycle (original investment; excluded from social-cost totals) ----
I0 = p.plant.newCapex * Ppl * kW;
L.originalInvestment = I0;
L.remainingBook = d.book;
L.shareStrandedIfRetired = d.book / I0;
L.yearsAddedService = yrsServe;
L.note = '原始投资对两种选择都已发生；改造使剩余账面价值对应的资产继续服役，而非提前核销。';

A.items = items;
A.summary = S;
A.breakEven = B;
A.owner = O;
A.lifecycle = L;
end

function v = capitalFactor(r, N)
if r == 0
    v = 1 ./ N;
else
    v = r ./ (1 - (1 + r) .^ (-N));
end
end
