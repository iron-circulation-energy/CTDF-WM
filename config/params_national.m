function n = params_national()
%PARAMS_NATIONAL Assessment parameters for China's 31 provinces.
%   Iron-cycle physical and conversion parameters come from params_default('haoji'), ensuring consistency between the national and regional (CTDF-WM simulation) assessments;
%   this function adds only national-level data paths, ERA5 downloads, storage services, costs, and scenario parameters. Sources and status of each value appear in trailing comments and
%   the README's national assessment data section; status definitions match paramSources: literature / measured / to verify / scenario / PLACEHOLDER.
%
%   Storage service (natStorage): the provincial wind/solar mix (weighted by installed grid-connected wind and PV capacity in 2019) and temperature-responsive daily load form a firm supply unit with wind/solar +
%   seasonal storage; wind/solar capacity is sized by full-record energy balance (λ is the oversizing factor), and seasonal storage energy is obtained using an efficiency-adjusted
%   sequent-peak method. Daily analysis excludes intraday balancing (provided by short-duration storage, stated as an assumption in the paper). In the baseline, provincial hydropower is treated according to its 2019
%   consumption share as steady output (n.svc.hydro); 100% wind/solar is the upper-bound scenario.

p = params_default('haoji');
root = fileparts(fileparts(mfilename('fullpath')));
n.root = root;
n.dataDir = fullfile(root, 'data', 'national');            % Input data distributed with the code (sources in the README's national assessment data section)
n.outDir = fullfile(root, 'data_real', 'national');        % Download cache and results
n.figDir = fullfile(root, 'figures', 'national');

%% ERA5 (via the Open-Meteo historical weather API; conversion parameters match the Haoji case)
e = p.weather.era5;
e.rawDir = fullfile(n.outDir, 'raw');
e.years = 2014:2023;          % 10 complete years [scenario: limited by the free API's daily quota; extendable with an API key]
e.windCalYear = 2019;         % Wind-speed bias-correction year = provincial statistics year (National Energy Administration's 2019 grid-connected wind power statistics)
e.pause = 30;                 % s, request interval: the free API allows 5000 weighted calls/hour and 10000/day; one year of hourly data counts as about 26~39 calls
e.waits = [30, 120, 300];   % s, successive waits after rate limiting (HTTP 429) or network errors; skip a failed point rather than blocking for a long time
e.maxRetry = 4;
e.maxConsecutiveFail = 4;   % When consecutive failed point-years reach this value, treat the network as temporarily unavailable, pause downloads, and retain downloaded data
e.apikey = '';                % Optional Open-Meteo commercial API key (when nonempty, use customer-archive-api without free-tier quotas)
e.minYears = 3;               % Assess only when all provinces have complete data for at least this many years (including the correction year); otherwise prompt to resume later
e.curtailAdjust = true;
% If a wind representative point has excessively low ERA5 wind speed and cannot meet the correction target, borrow a neighboring province's wind point (retaining its temporal pattern), then calibrate to local utilization hours.
% Mountain wind farms often lie on ridges, whose wind speeds are substantially underestimated by ERA5 grid averages; neighboring representative points better capture regional weather processes.
e.windDonor = struct('prov', {{'重庆市', '西藏自治区'}}, 'donor', {{'贵州省', '青海省'}});       % Correction target = utilization hours /(1 − wind curtailment rate), i.e., available generation hours without curtailment
n.era5 = e;

%% Iron cycle (consistent with the regional assessment)
n.fe.hFe = p.iron.hFe;                         % MWh/t [9] literature
n.fe.mOx = p.iron.oxMassRatio;                 % t(Fe2O3)/t(Fe)
n.fe.kappa = p.station.kappa(1);               % MWh_H2/MWh_Fe, 1.04 (off-gas recycling, consistent with green ammonia) [34]; scenario kappa161 uses the conservative nonrecycling value [9,33]
n.fe.etaEl = p.station.etaEl(1);               % Electrolysis efficiency [to verify]
n.fe.eps = p.station.epsAux(1);                % MWh_el/t_Fe [9] literature
% Retrofitted-unit net generation efficiency = 0.1229/b, where b is the national average net coal consumption of 305.5 gce/kWh for thermal power plants of 6000 kW and above (current value cited in the National Coal Power Unit Retrofit and Upgrade Implementation Plan,
% NDRC Operation [2021] No. 1519), literature. Units commissioned after 2005 are predominantly supercritical/ultrasupercritical and more efficient; the national average is conservative.
n.fe.etaSt = 0.1229 / 0.3055;
n.fe.capEl = p.station.capexElPerKw;           % CNY/kW electrolyzer capital cost (IEA 2025: China USD 600~1200/kW), literature; identical to the hydrogen route
n.fe.capRed = p.station.capexRedPerKwFe;       % CNY/kW_Fe reduction plant (≈898 €/kW_Fe [9]) [to verify]
n.fe.capRetro = p.plant.retrofitFrac * p.plant.newCapex;   % CNY/kW retrofit cost = retrofit fraction [9] × new-build cost (see n.coal.capex)
n.fe.price = p.iron.price;                     % CNY/t iron powder (estimated from iron ore on an Fe basis + electricity for initial reduction; see params_default) [derived from literature]
n.fe.siloPerT = 50;                            % CNY/t storage facility capital cost (open/semi-enclosed bulk stockyard scale) [scenario]; siloHigh uses 500 (fully enclosed silo scale)
n.fe.loss = p.plant.loss(1);                   % Loss per cycle (dust-collection efficiency > 99.5%, including handling and reduction wear) [scenario]
n.fe.lifeSt = 25;                              % years, reduction station and electrolyzer [scenario]
n.fe.lifeRetro = 15;                           % years, amortization period for the retrofit (units commissioned after 2005 have roughly 10~20 years of remaining life after 2035) [scenario]

%% Hydrogen storage comparison
n.h2.etaEl = n.fe.etaEl;                       % Same as the iron route
n.h2.etaGT = 0.50;                             % Hydrogen turbine efficiency: combined cycle about 0.55~0.60, simple cycle about 0.40; use 0.50 for seasonal peaking [scenario]
n.h2.capEl = n.fe.capEl;
n.h2.capGT = 3000;                             % CNY/kW, hydrogen turbine (domestic gas combined cycle about 2500~3000 CNY/kW; hydrogen blending/pure-hydrogen modifications cost extra) [scenario]
n.h2.life = 25;
n.fx = 7.1217;                                 % CNY/USD, 2024 average RMB exchange rate (National Bureau of Statistics 2024 Statistical Communiqué), literature
% Hydrogen storage capacity cost (CNY/kWh_H2, LHV 33.33 kWh/kg): salt cavern USD 20~40/kg, aboveground pressure vessel USD 400~700/kg
% (Burke, Ogden, Fulton & Cerniauskas 2024, UC Davis ITS UCD-ITS-RR-24-17; salt-cavern values agree with the scale-dependent correlation of Papadias & Ahluwalia 2021,
%  Int. J. Hydrogen Energy, doi:10.1016/j.ijhydene.2021.08.028)
n.h2.storeSalt = 30 * n.fx / 33.33;            % ≈ 6.5, range [20, 40] USD/kg, literature
n.h2.storeSaltRange = [20, 40] * n.fx / 33.33;
n.h2.storeTank = 550 * n.fx / 33.33;           % ≈ 119, range [400, 700] USD/kg, literature
n.h2.storeTankRange = [400, 700] * n.fx / 33.33;
n.h2.lifeStore = 25;
n.h2.saltTierMax = 2;                          % Salt-cavern availability: 1 operating/demonstration, 2 under construction or pilot/feasibility study (salt_cn.csv); 3 is the optimistic scenario

%% Green ammonia comparison (an official coal-power decarbonization route: green-ammonia co-firing or pure-ammonia combustion, reusing retrofitted coal units)
% Ammonia NH3 lower heating value 18.6 GJ/t = 5.17 MWh/t; stoichiometric hydrogen demand 0.1776 t H2/t NH3 = 5.92 MWh_H2(LHV)/t, i.e., 1.145 MWh_H2/MWh_NH3.
n.nh3.h2PerNH3 = 0.1776 * 33.33 / 5.17;        % MWh_H2/MWh_NH3, stoichiometric, literature
n.nh3.elSyn = 0.5 / 5.17;                      % MWh_el/MWh_NH3: air separation, synthesis loop, and compression about 0.3~0.7 MWh/t NH3 [to verify]
n.nh3.elSynRange = [0.3, 0.7] / 5.17;
n.nh3.etaSt = n.fe.etaSt;                      % Retrofitted-unit net efficiency with pure-ammonia combustion, assumed equal to iron combustion [scenario]
n.nh3.capSyn = 900 * n.fx;                     % CNY/kW_NH3: ammonia synthesis + air separation, about 600~1500 USD/kW_NH3 [to verify]
n.nh3.capSynRange = [600, 1500] * n.fx;
n.nh3.store = 0.15 * n.fx;                     % CNY/kWh_NH3: atmospheric-pressure refrigerated liquid-ammonia tanks about 0.1~0.3 USD/kWh [to verify]
n.nh3.storeRange = [0.1, 0.3] * n.fx;
n.nh3.capRetro = n.fe.capRetro;                % CNY/kW: pure-ammonia burners, denitrification, and safety retrofit, using the same fraction as iron retrofit [scenario]
n.nh3.life = 25;
% Ammonia co-firing ceiling in retrofitted boilers (fuel heat share). Baseline 1 (pure-ammonia combustion, future technology state, favorable to ammonia). Demonstrated large-scale co-firing:
% Wanneng Tongling 300 MW unit, 10%~35% (2023, Engineering 2024, doi:10.1016/j.eng.2024.06.003); CHN Energy Taishan 600 MW unit (2023);
% JERA Hekinan Unit 4, 1 GW, 20% (2024), targeting ≥ 50% in the 2030s and pure ammonia in the 2040s; the National Development and Reform Commission and National Energy Administration's
% Action Plan for Low-Carbon Coal Power Retrofit and Construction (2024—2027) requires retrofitted units to support at least 10% green-ammonia co-firing. Scenarios nh3Blend50 / nh3Blend35.
% Any heat share unmet by ammonia is supplied by iron-powder co-firing in the same unit (zero-carbon accounting; see natPortfolio); iron combustion itself has only 1 MW-scale demonstrations, so both technologies have low maturity.
n.nh3.blendMax = 1;
n.nh3.lifeStore = 30;

%% Sustainability indicators (natSustain)
n.water.perKgH2 = 15;                          % L/kg H2: electrolysis water demand including purified-water preparation losses; stoichiometric 9 L/kg, typically 10~20 L/kg [to verify]
n.water.stoich = 9;                            % L/kg H2: water produced by hydrogen reduction of iron and recoverable by condensation (stoichiometric)
n.makeupCO2 = [0.1, 2.0];                      % t CO2/t Fe: emission-intensity range for makeup iron from green-hydrogen direct reduction to blast furnace–basic oxygen furnace production [to verify]

%% Monte Carlo (natMonteCarlo; resample cost and technology parameters for the baseline national storage service to test robustness of the optimal-route ranking)
n.mc.draws = 300;
n.mc.seed = 20261031;
n.mc.retrofitFrac = [0.05, 0.30];              % Retrofit investment as a fraction of new-build cost
n.mc.loss = [0.001, 0.01];                     % Iron loss per cycle
n.mc.kappa = [0.95, 1.61];                     % Reduction hydrogen demand MWh_H2/MWh_Fe
n.mc.siloPerT = [50, 500];                     % CNY/t iron-powder storage facilities

%% Wind/solar generation costs (input electricity price = provincial wind/solar mix LCOE × surplusValue)
% 2021 onshore wind capital cost: 5800 CNY/kW on plains and 7200 CNY/kW in mountains; ground-mounted PV about 4150 CNY/kW
% (China Renewable Energy Development Report 2021, China Renewable Energy Engineering Institute; China Energy News, 2022-06-27), literature
n.re.capexW = 5800;
n.re.capexWRange = [4000, 7200];               % Lower bound is the post-2023 price-decline scenario [scenario]
n.re.capexS = 4150;
n.re.capexSRange = [2800, 4150];               % [scenario]
n.re.lifeW = 20;                               % years [scenario]
n.re.lifeS = 25;                               % years [scenario]
n.re.om = 0.02;                                % Annual O&M cost rate [scenario]
n.re.surplusValue = 1.0;                       % 1: charging electricity priced at wind/solar LCOE; 0: priced as zero-cost curtailed electricity [scenario]

%% General economic parameters
n.r = 0.06;                                    % Discount rate [scenario]
n.om = 0.02;                                   % Annual O&M cost rate for storage equipment (commonly 1%~3% in LCOS literature) [scenario]

%% Transport
% National railway freight follows the two-part China Railway tariff: base1 + perKm × distance per tonne. Coal uses tariff No. 4, with base rate 1 of 16.3 CNY/t and base rate 2 of
% 0.098 CNY/(t·km), plus the railway construction fund of 0.033 CNY/(t·km) (Sohu, 2019-07, citing the China Railway tariff table), literature; iron ore uses the lower tariff No. 2,
% so using the coal tariff is conservative. Haoji Railway section tariffs of 0.174~0.2024 CNY/(t·km) apply only to the regional case.
n.rail.base1 = 16.3;
n.rail.perKm = 0.098 + 0.033;
n.rail.detour = 1.3;                           % Railway distance / great-circle distance [scenario]
n.rail.speed = 605;                            % km/d (the full 1813.5 km Haoji line takes about 3 d) [to verify]
n.rail.dwell = 2;                              % d, total loading/unloading dwell time at both ends (about 1 d each for bulk freight trains) [scenario]
n.uhv.tariff = 0.0701;                         % CNY/kWh (NDRC Price [2018] No. 684, Jiuquan–Hunan ±800 kV), literature
n.uhv.loss = 0.065;                            % Line-loss rate (same source), literature
n.uhv.includeConstruction = false;             % Whether to include UHV DC lines under construction [scenario]

%% Coal power and storage service
% Units at risk of stranding: commissioned in or after 2005. With a 30-year design life, these units retain useful life in 2035 and account for most premature-retirement
% losses under carbon-neutrality pathways [scenario]; sensitivity cutoff 2010 (young2010 scenario).
n.coal.yearMin = 2005;
n.coal.capex = p.plant.newCapex;               % CNY/kW, new coal-power capital cost (2021 cost level: about 3700 for 2×660 MW and 3373 for 2×1000 MW,
n.coal.capexRange = [3373, 3700];              %   China Electric Power Planning & Engineering Institute, Reference Cost Indicators for Thermal Power Engineering Quota Design (2021 Cost Level)), literature
n.coal.life = 30;                              % years, design life [scenario]
n.coal.retireYear = 2035;                      % Premature-retirement reference year (remaining-life value depreciated linearly to that year) [scenario]; also report 2030 and 2040
% Hydropower treatment in storage service: if hydro = true, provincial hydropower is treated according to its 2019 consumption share (renewable share − nonhydro share, including imports from other regions)
% as steady output, and wind/solar + seasonal storage serve the remaining load; false gives 100% wind/solar (upper bound, fullRE scenario). Nuclear and biomass are conservatively excluded.
n.svc.hydro = true;
n.svc.lambda = 1.0;                            % Wind/solar oversizing factor (relative to energy-balanced capacity) [scenario]; sensitivities 1.25 and 1.5
n.svc.pinQ = 0.95;                             % Charging power equals a quantile of daily surplus power (surplus above this is curtailed) [scenario]
n.svc.etaRef = 'fe';                           % Storage service is sized using the iron route's round-trip efficiency ('fe' or 'h2')
n.load.mode = 'temp';                          % 'temp': daily load responds to temperature at the PV representative point; 'flat': constant load
n.load.coolBase = e.loadCoolBase;              % °C [to verify] (same as the Haoji case)
n.load.coolCoef = e.loadCoolCoef;
n.load.heatBase = e.loadHeatBase;
n.load.heatCoef = e.loadHeatCoef;
n.regime.low = p.weather.regLow;               % Low-wind/solar day: daily wind/solar output / seasonal baseline < 0.6 (consistent with the regional assessment)
n.regime.high = p.weather.regHigh;
n.stats.dQuantile = p.stats.dQuantile;
n.stats.deltaQuantile = p.stats.deltaQuantile;
n.steel2019 = 996.34e6;                        % t, 2019 national crude steel production (National Bureau of Statistics 2019 Statistical Communiqué on National Economic and Social Development), literature

%% Scenario set (natAssess evaluates each scenario and writes results to R.scen)
n.scenarios = struct( ...
    'name', {'base', 'fullRE', 'freeSurplus', 'reLow', 'lambda125', 'lambda150', 'saltConservative', ...
             'saltOptimistic', 'uhvConstruction', 'kappa161', 'cheapTech', 'h2Service', 'young2010', 'siloHigh', ...
             'etaEl70', 'retrofit5', 'retrofit30', 'loss1pct', 'mix2024', 'pv2035', 'nh3Cheap', 'nh3Blend50', 'nh3Blend35'}, ...
    'label', {'基准', '100% 风光（不计水电）', '充电电量零价', '风光造价下限', '风光超配 1.25', '风光超配 1.5', ...
              '盐穴保守（仅第 1 级）', '盐穴乐观（含第 3 级）', '计入在建特高压', '还原氢耗 1.61（不循环）', '设备投资减半', ...
              '储能服务按氢效率', '搁浅机组 2010 年后', '储存设施 500 元/t', '电解效率 0.70', '改造投资 5%', ...
              '改造投资 30%', '每循环损耗 1%', '2024 年风光结构', '2035 年光伏主导', '绿氨设备与储罐下限', ...
              '氨掺烧上限 50%', '氨掺烧上限 35%'}, ...
    'set', {{}, {'svc.hydro', false}, {'re.surplusValue', 0}, ...
            {'re.capexW', n.re.capexWRange(1), 're.capexS', n.re.capexSRange(1)}, ...
            {'svc.lambda', 1.25}, {'svc.lambda', 1.5}, {'h2.saltTierMax', 1}, {'h2.saltTierMax', 3}, ...
            {'uhv.includeConstruction', true}, {'fe.kappa', 1.61}, ...
            {'fe.capEl', n.fe.capEl / 2, 'fe.capRed', n.fe.capRed / 2, 'h2.capEl', n.h2.capEl / 2}, ...
            {'svc.etaRef', 'h2'}, {'coal.yearMin', 2010}, {'fe.siloPerT', 500}, ...
            {'fe.etaEl', 0.70, 'h2.etaEl', 0.70}, ...
            {'fe.capRetro', 0.05 * n.coal.capex, 'nh3.capRetro', 0.05 * n.coal.capex}, ...
            {'fe.capRetro', 0.30 * n.coal.capex, 'nh3.capRetro', 0.30 * n.coal.capex}, ...
            {'fe.loss', 0.01}, ...
            {'svc.windOdds', 0.57}, ...
            {'svc.windOdds', 0.40}, ...
            {'nh3.capSyn', n.nh3.capSynRange(1), 'nh3.store', n.nh3.storeRange(1), 'nh3.elSyn', n.nh3.elSynRange(1)}, ...
            {'nh3.blendMax', 0.50}, {'nh3.blendMax', 0.35}});
% Scenario notes: mix2024 scales each province's wind/PV capacity ratio from the 2019 national mix (about 210, 204 GW) to the end-2024 mix (wind about 521 GW, PV about 887 GW)
% proportionally (multiply wind-capacity-share odds by 0.57); pv2035 assumes further PV dominance (multiply odds by 0.40) [scenario].
n.svc.windOdds = 1;
% Portfolio optimization (natPortfolio): each province uses a daily linear program to optimize a mix of iron (FeL), salt-cavern hydrogen, tank hydrogen, and green ammonia,
% meeting the same discharge demand jointly; iron and ammonia share retrofittable coal capacity. Solve only for the following scenarios (not in Monte Carlo).
n.portfolio.enable = true;
% Test one setting for each key fuel-route comparison assumption: iron's reduction hydrogen demand (kappa161: conservative nonrecycling case, unfavorable to iron),
% ammonia equipment cost (nh3Cheap, favorable to ammonia), and ammonia co-firing ceiling (nh3Blend50, nh3Blend35, unfavorable to ammonia). Do not combine scenarios.
n.portfolio.scenarios = {'base', 'kappa161', 'nh3Cheap', 'nh3Blend50', 'nh3Blend35'};
n.portfolio.minShare = 0.05;                     % Minimum discharge-energy share counted as entering the optimal portfolio
end
