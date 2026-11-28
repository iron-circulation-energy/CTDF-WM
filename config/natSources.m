function T = natSources(n)
%NATSOURCES National assessment data and parameter sources (national-level data and parameters table in the paper). Status definitions match paramSources.
%   T = natSources(n), n = params_national(). References correspond to the data-source list [N1]—[N13] in the README's national assessment data section.

f = @(v) strjoin(arrayfun(@(a) sprintf('%.4g', a), v(:)', 'UniformOutput', false), '/');
rows = {
    '燃煤电厂（位置、容量、投运年）', 'GPPD v1.3.0 中 GCPT 来源的中国燃煤电厂 874 座', '—', '[N1]（约 2019 年；剔除与 GCPT 重复的其他来源记录）', '实测'
    '省级行政区底图', '用户提供的标准地图 GeoJSON', '—', '投稿时注明审图号', '实测'
    '风电装机、利用小时、弃风率', '2019 年 31 省', 'MW、h、%', '[N2]', '实测'
    '光伏装机', '2019 年 31 省', 'MW', '[N3]', '实测'
    '全社会用电量', '可再生能源消纳量 / 消纳比重（2019）', 'GWh', '[N4]', '实测'
    '逐时风速、辐射、气温', sprintf('ERA5 %d—%d', n.era5.years(1), n.era5.years(end)), '—', '[N5]', '实测'
    '风光代表点', 'GPPD 风电、光伏电厂装机加权中心点', '—', '[N1]', '实测'
    '特高压直流线路', '29 回（25 回运行、4 回在建；昆柳龙三端直流按两个受端记录）', 'MW、km', '[N6]；送受端换流站经新闻报道核对', '文献'
    '盐穴条件（省级等级）', '第 1 级 2 省、第 2 级 5 省、第 3 级 4 省；基准取第 1—2 级', '—', '[N7]—[N11]；保守/乐观情景取第 1 级/第 1—3 级', '文献'
    '储氢容量投资（盐穴）', f(n.h2.storeSaltRange), '元/kWh_H2', '[N12]（20—40 美元/kg）', '文献'
    '储氢容量投资（储罐）', f(n.h2.storeTankRange), '元/kWh_H2', '[N12]（400—700 美元/kg）', '文献'
    '陆上风电单位造价', f(n.re.capexW), '元/kW', '[N13]（2021 年平原 5800、山地 7200）', '文献'
    '地面光伏单位造价', f(n.re.capexS), '元/kW', '[N13]（2021 年）', '文献'
    '特高压输电价、线损率', [f(n.uhv.tariff), '、', f(n.uhv.loss)], '元/kWh、—', '发改价格〔2018〕684 号', '文献'
    '2019 年全国粗钢产量', f(n.steel2019 / 1e6), 'Mt', '国家统计局 2019 年统计公报', '文献'
    '汇率', f(n.fx), '元/美元', '国家统计局 2024 年统计公报（年平均汇率）', '文献'
    '铁路运价（两部制）', [f(n.rail.base1), ' 元/t + ', f(n.rail.perKm), ' 元/(t·km)'], '—', '国铁 4 号运价 + 铁路建设基金', '文献'
    '铁路绕行系数', f(n.rail.detour), '—', '—', '情景'
    '电解效率（LHV）', f(n.fe.etaEl), '—', '碱性电解 60%—65%（Enagás 2025）；敏感性 0.70', '文献'
    '电解槽装机投资', f(n.fe.capEl), '元/kW', 'IEA Global Hydrogen Review 2025：中国 600—1200 美元/kW', '文献'
    '还原厂投资', f(n.fe.capRed), '元/kW_Fe', '[9] 898 €/kW_Fe 折算', '文献'
    '铁粉单价', f(n.fe.price), '元/t', '铁矿石折铁 + 首次还原电耗推算', '文献推算'
    '储存设施投资', f(n.fe.siloPerT), '元/t', '敏感性 500（情景 siloHigh）', '情景'
    '每循环颗粒损耗', f(n.fe.loss), '—', '除尘效率 > 99.5%', '情景'
    '搁浅风险机组投运年下限', f(n.coal.yearMin), '年', '—', '情景'
    '风光超配倍数 λ', f(n.svc.lambda), '—', '敏感性 1.25、1.5', '情景'
    '充电功率分位数', f(n.svc.pinQ), '—', '—', '情景'
    '氢燃机效率', f(n.h2.etaGT), '—', '联合循环 0.55—0.60、简单循环约 0.40 的中间值', '情景'
    '氢燃机投资', f(n.h2.capGT), '元/kW', '国内燃气联合循环造价量级', '情景'
    '折现率、运维费率', [f(n.r), '、', f(n.om)], '—', 'LCOS 文献常用取值', '情景'
    '改造机组供电效率', f(n.fe.etaSt), '—', '0.1229/0.3055（全国平均供电煤耗 305.5 g/kWh，发改运行〔2021〕1519 号）', '文献'
    '新建煤电单位造价', f(n.coal.capex), '元/kW', '火电工程限额设计参考造价指标（2021 年水平）3373—3700', '文献'
    '煤电设计寿命、提前退役基准年', [f(n.coal.life), '、', f(n.coal.retireYear)], '年', '另报 ±5 年', '情景'
    '水电处理', '按 2019 年消纳占比平稳出力', '—', '[N4]；100% 风光为上界情景', '情景'
    };
T = cell2table(rows, 'VariableNames', {'item', 'value', 'unit', 'source', 'status'});
end
