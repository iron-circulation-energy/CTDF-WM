function logE1Comprehensive(fid, A, outDir)
%LOGE1COMPREHENSIVE Log and export comprehensive-accounting (e1Comprehensive) line items and totals under each accounting basis (100 million CNY).
it = A.items;
for k = 1:height(it)
    logMsg(fid, 'E1 comprehensive accounting [%s] %s: annual adjustment %+.2f × 10^8 CNY/year, retained asset-value adjustment %+.1f × 10^8 CNY (%s).', it.category{k}, ...
        it.item{k}, it.dAnnual(k) / 1e8, it.dRV(k) / 1e8, it.basis{k});
end
S = A.summary;
nm = {'base', '原核算'; 'core', '核心（当前成本）'; 'coreToday_design', '核心 + 储氢缓冲设计（当前成本）'; ...
    'allToday', '核心 + 设计 + 副产品（当前成本）'; 'core2030', '核心（2030 年成本）'; ...
    'design2030', '核心 + 储氢缓冲设计（2030 年成本）'; 'all2030', '核心 + 设计 + 副产品（2030 年成本）'; ...
    'kappaToday', '核心 + 还原氢耗情景（当前成本）'; 'kappa2030', '核心 + 设计 + 还原氢耗情景（2030 年成本）'; ...
    'all2030kappa', '核心 + 设计 + 还原氢耗情景 + 副产品（2030 年成本）'; ...
    'coreRail', '核心 + 铁路边际成本（当前成本）'; 'all2030Rail', '核心 + 设计 + 副产品 + 铁路边际成本（2030 年成本）'; ...
    'all2030RailPolicy', '核心 + 设计 + 副产品 + 铁路边际成本 + 消纳责任权重（2030 年成本）'};
for k = 1:size(nm, 1)
    logMsg(fid, 'E1 comprehensive accounting %s: annual cost difference %+.2f × 10^8 CNY/year; retained asset value: common accounting horizon %d years, %+.1f × 10^8 CNY; life-extension horizon %d years, %+.1f × 10^8 CNY.', ...
        nm{k, 2}, S.(nm{k, 1}) / 1e8, S.Nrem, S.(['RV_' nm{k, 1}]) / 1e8, S.Nlong, S.(['RVlong_' nm{k, 1}]) / 1e8);
end
if isfield(S, 'railFracBreakEven') && isfinite(S.railFracBreakEven)
    logMsg(fid, 'E1 break-even (most favorable accounting): retrofit outperforms replacement when marginal rail operating cost is below %.1f%% of the freight tariff.', 100 * S.railFracBreakEven);
end
if isfield(A, 'breakEven')
    B = A.breakEven;
    logMsg(fid, ['E1 break-even (electrolyzer unit investment declines in both routes): core accounting %.2f times (%.0f CNY/kW), ', ...
        'core + design (2030 reduction plant) %.2f times (%.0f CNY/kW), reduction-hydrogen-demand scenario %.2f times (%.0f CNY/kW); <= 0 means electrolyzer cost reduction alone cannot reach break-even.'], ...
        B.fEl_core, B.perKw_core, B.fEl_design2030, B.perKw_design2030, B.fEl_kappa2030, B.perKw_kappa2030);
end
O = A.owner;
fom = 0;
if isfield(O, 'fixedOMPV'), fom = O.fixedOMPV; end
logMsg(fid, 'E1 investor perspective (plant owner): present value of capacity payments %.1f × 10^8 CNY, retrofit and life-extension investment %.1f × 10^8 CNY, present value of fixed O&M %.1f × 10^8 CNY; decommissioning: immediate retirement %.1f, present value after retrofit deferral %.1f × 10^8 CNY; owner net value of retrofit relative to retirement %+.1f × 10^8 CNY; additionally avoids book-value write-offs of %.1f × 10^8 CNY.', ...
    O.capacityRevenuePV / 1e8, O.retrofitPlantCapex / 1e8, fom / 1e8, O.decomRetire / 1e8, O.decomRetrofitPV / 1e8, ...
    O.netOwnerRetrofitMinusRetire / 1e8, O.avoidedWriteOff / 1e8);
L = A.lifecycle;
logMsg(fid, 'E1 full life cycle: original investment %.1f × 10^8 CNY, remaining book value %.1f × 10^8 CNY (%.0f%% stranded upon retirement), retrofit extends service by %.1f years.', ...
    L.originalInvestment / 1e8, L.remainingBook / 1e8, 100 * L.shareStrandedIfRetired, L.yearsAddedService);
if nargin >= 3 && ~isempty(outDir)
    T = A.items;
    T.dAnnual_yi = T.dAnnual / 1e8;
    T.dRV_yi = T.dRV / 1e8;
    writetable(T, fullfile(outDir, 'E1_comprehensive.csv'), 'Encoding', 'UTF-8');
end
end
