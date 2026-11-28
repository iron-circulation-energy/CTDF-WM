function p = params_default(caseName)
%PARAMS_DEFAULT All default parameters.
%   p = params_default('smoke') returns smoke-test parameters (2 reduction stations, 3 plants, 1 hub, 2 synthetic weather years).
%   p = params_default('full') returns full-case parameters (3 reduction stations, 6 plants, 2 hubs, 30 weather years).
%   p = params_default('haoji') returns the Haoji Railway–Yangtze corridor case (same size as full; nodes correspond to actual sites and generating units,
%                               weather and load come from ERA5 reanalysis; also call p = prepareRealData(p); see main and the README's regional case data section).
%
%   Units: material t (iron equivalent), energy MWh, power MW, cost CNY, time d and h.
%   Values marked PLACEHOLDER are for smoke tests and workflow debugging;
%   values marked [to verify] come from literature or industry experience and require source verification before submission. See paramSources.m for parameter sources.
%
%   Scale calibration (PLACEHOLDER): wind/solar capacity, load, backup capacity, and reduction power are calibrated so that mean iron burn under minimum-output constraints
%   is below mean absorbable reduction throughput (smoke-test ratio approximately 1.4), ensuring a sustainable iron–oxide cycle. Capacity shortages cause
%   zero unserved load, so unserved load arises only from iron shortages. Recalibrate when replacing inputs with observed data.

if nargin < 1 || isempty(caseName)
    caseName = 'smoke';
end
caseName = lower(char(caseName));
sizeName = caseName;                 % Scale tier: the haoji case uses the same data volume, network width, seed count, etc. as full
if strcmp(caseName, 'haoji')
    sizeName = 'full';
end
projRoot = fileparts(fileparts(mfilename('fullpath')));
p = struct();
p.caseName = caseName;
p.seed = 2026;                       % Global base random seed

%% 1 Network topology (nodes: name, type R/P/H, region; links: origin, destination, material, mode, τ_e(d), L_e(km), capacity F̄_e(t/d))
switch caseName
    case 'smoke'
        p.net.nodes = { ...
            'R1', 'R', 'west'; ...
            'R2', 'R', 'west'; ...
            'P1', 'P', 'east'; ...
            'P2', 'P', 'east'; ...
            'P3', 'P', 'coast'; ...
            'H1', 'H', 'central'};
        p.net.lines = { ...
            'R1', 'H1', 'Fe', 'rail',  2, 1200, 6.0e4; ...
            'R2', 'H1', 'Fe', 'rail',  2, 1100, 6.0e4; ...
            'H1', 'P1', 'Fe', 'rail',  1,  300, 6.0e4; ...
            'H1', 'P2', 'Fe', 'rail',  1,  400, 6.0e4; ...
            'R2', 'P3', 'Fe', 'water', 6, 2500, 1.0e5; ...
            'P1', 'H1', 'Ox', 'rail',  1,  300, 6.0e4; ...
            'P2', 'H1', 'Ox', 'rail',  1,  400, 6.0e4; ...
            'H1', 'R1', 'Ox', 'rail',  2, 1200, 6.0e4; ...
            'H1', 'R2', 'Ox', 'rail',  2, 1100, 6.0e4; ...
            'P3', 'R2', 'Ox', 'water', 6, 2500, 1.0e5};
        plantNames = {'P1'; 'P2'; 'P3'};
        plantPmax = [600; 600; 1000];                     % MW，PLACEHOLDER
        stationNames = {'R1'; 'R2'};
        stationPred = [1250; 1250];                       % MW (total electrolysis + reduction power), PLACEHOLDER
        hubNames = {'H1'};
        p.re.capW = 9000;                                 % MW installed wind capacity, PLACEHOLDER
        p.re.capS = 6000;                                 % MW installed solar PV capacity, PLACEHOLDER
        p.load.mean = 3000;                               % MW mean load, PLACEHOLDER
        p.backup.pmax = 1200;                             % MW other dispatchable resources (fossil backup or imports), PLACEHOLDER
    case 'full'
        p.net.nodes = { ...
            'R1', 'R', 'west'; 'R2', 'R', 'west'; 'R3', 'R', 'northwest'; ...
            'P1', 'P', 'central'; 'P2', 'P', 'central'; 'P3', 'P', 'central'; ...
            'P4', 'P', 'coast'; 'P5', 'P', 'coast'; 'P6', 'P', 'coast'; ...
            'H1', 'H', 'railhub'; 'H2', 'H', 'port'};
        p.net.lines = { ...
            'R1', 'H1', 'Fe', 'rail',  2, 1200, 8.0e4; ...
            'R2', 'H1', 'Fe', 'rail',  2, 1100, 8.0e4; ...
            'R3', 'H2', 'Fe', 'rail',  3, 1500, 8.0e4; ...
            'R2', 'H2', 'Fe', 'rail',  3, 1600, 8.0e4; ...     % Interregional link connecting the two subnetworks (joint operation of multiple plants)
            'H1', 'P1', 'Fe', 'rail',  1,  300, 6.0e4; ...
            'H1', 'P2', 'Fe', 'rail',  1,  350, 6.0e4; ...
            'H1', 'P3', 'Fe', 'rail',  1,  450, 6.0e4; ...
            'H2', 'P4', 'Fe', 'water', 2,  600, 1.0e5; ...
            'H2', 'P5', 'Fe', 'water', 3,  900, 1.0e5; ...
            'H2', 'P6', 'Fe', 'water', 4, 1200, 1.0e5; ...
            'P1', 'H1', 'Ox', 'rail',  1,  300, 6.0e4; ...
            'P2', 'H1', 'Ox', 'rail',  1,  350, 6.0e4; ...
            'P3', 'H1', 'Ox', 'rail',  1,  450, 6.0e4; ...
            'H1', 'R1', 'Ox', 'rail',  2, 1200, 8.0e4; ...
            'H1', 'R2', 'Ox', 'rail',  2, 1100, 8.0e4; ...
            'P4', 'H2', 'Ox', 'water', 2,  600, 1.0e5; ...
            'P5', 'H2', 'Ox', 'water', 3,  900, 1.0e5; ...
            'P6', 'H2', 'Ox', 'water', 4, 1200, 1.0e5; ...
            'H2', 'R3', 'Ox', 'rail',  3, 1500, 8.0e4; ...
            'H2', 'R2', 'Ox', 'rail',  3, 1600, 8.0e4};        % Interregional link
        plantNames = {'P1'; 'P2'; 'P3'; 'P4'; 'P5'; 'P6'};
        plantPmax = [600; 600; 1000; 660; 1000; 1000];   % MW，PLACEHOLDER
        stationNames = {'R1'; 'R2'; 'R3'};
        stationPred = [1700; 1700; 1700];                % MW，PLACEHOLDER
        hubNames = {'H1'; 'H2'};
        p.re.capW = 18000;
        p.re.capS = 12000;
        p.load.mean = 6000;
        p.backup.pmax = 2400;
    case 'haoji'
        % Haoji Railway–Yangtze corridor case (README regional case data section; see paramSources for parameter sources):
        %   Reduction stations R1 Uxin Banner (near Haolebaoji South, the Haoji Railway origin), R2 Jingbian (Yulin), and R3 Hanggin Banner (Kubuqi Desert base), all in the western region;
        %   Hubs H1 Jingzhou (Jiangling) coal rail–water storage and distribution base, H2 Yueyang (Huarong) rail–water intermodal base;
        %   Plants are coal-fired units commissioned after 2011 along the Haoji Railway and Yangtze River (units at risk of stranding, consistent with the national-level scope; plant coordinates, total capacity, and
        %   commissioning years are from GCPT records in GPPD v1.3.0; designated units within each plant are retrofitted; see p.site).
        %   Link delay τ = ceil(L/605): 605 km/d is the average speed for the 1813.5 km Haoji line over approximately 3 d (including handling, rounded up);
        %   Yangtze barging is estimated at approximately 240 km/d (10 km/h) [to verify]. Link lengths marked as estimates are map-based estimates [to verify].
        %   Link capacity F̄_e is a scenario assumption: 8×10⁴ t/d per railway link (approximately 29 million t/year, about 15% of Haoji's 200 million t/year design capacity),
        %   6×10⁴ t/d for feeder transport, and 1×10⁵ t/d on the Yangtze.
        p.net.nodes = { ...
            'R1', 'R', 'west'; 'R2', 'R', 'west'; 'R3', 'R', 'west'; ...
            'P1', 'P', 'central'; 'P2', 'P', 'central'; 'P3', 'P', 'central'; ...
            'P4', 'P', 'central'; 'P5', 'P', 'central'; 'P6', 'P', 'central'; ...
            'H1', 'H', 'railhub'; 'H2', 'H', 'railhub'};
        p.net.lines = { ...
            'R1', 'H1', 'Fe', 'rail',  3, 1260, 8.0e4; ...   % Haolebaoji–Jingzhou 1260 km (Industry Information Network, 2019)
            'R2', 'H1', 'Fe', 'rail',  2, 1100, 8.0e4; ...   % Jingbian–Jingzhou (estimate: 1260 − 160)
            'R3', 'H2', 'Fe', 'rail',  3, 1678, 8.0e4; ...   % Hanggin Banner–Yueyang (estimate: 1428 + 250)
            'R2', 'H2', 'Fe', 'rail',  3, 1268, 8.0e4; ...   % Jingbian–Yueyang (estimate: 1428 − 160), cross-hub link
            'H1', 'P1', 'Fe', 'rail',  1,   20, 6.0e4; ...   % Jiangling storage and distribution base–Huadian Jiangling plant (estimate)
            'H1', 'P2', 'Fe', 'rail',  1,  130, 6.0e4; ...   % Jingzhou–Huaneng Jingmen plant (estimate: great-circle distance 114 km × 1.15)
            'H2', 'P3', 'Fe', 'rail',  1,  175, 6.0e4; ...   % Yueyang–Huadian Changde plant (estimate: great-circle distance 134 km × 1.3)
            'H2', 'P4', 'Fe', 'water', 1,   70, 1.0e5; ...   % Huarong base–Huaneng Yueyang plant (Chenglingji), Yangtze (estimate)
            'H2', 'P5', 'Fe', 'water', 1,  120, 1.0e5; ...   % Chenglingji–Puqi plant (Chibi), Yangtze (estimate: great-circle distance 99 km)
            'H2', 'P6', 'Fe', 'water', 3,  500, 1.0e5; ...   % Chenglingji–Jiujiang plant, Yangtze (estimate: Chenglingji–Wuhan approximately 230 km + Wuhan–Jiujiang approximately 270 km)
            'P1', 'H1', 'Ox', 'rail',  1,   20, 6.0e4; ...
            'P2', 'H1', 'Ox', 'rail',  1,  130, 6.0e4; ...
            'P3', 'H2', 'Ox', 'rail',  1,  175, 6.0e4; ...
            'P4', 'H2', 'Ox', 'water', 1,   70, 1.0e5; ...
            'P5', 'H2', 'Ox', 'water', 1,  120, 1.0e5; ...
            'P6', 'H2', 'Ox', 'water', 3,  500, 1.0e5; ...
            'H1', 'R1', 'Ox', 'rail',  3, 1260, 8.0e4; ...
            'H1', 'R2', 'Ox', 'rail',  2, 1100, 8.0e4; ...
            'H2', 'R3', 'Ox', 'rail',  3, 1678, 8.0e4; ...
            'H2', 'R2', 'Ox', 'rail',  3, 1268, 8.0e4};
        plantNames = {'P1'; 'P2'; 'P3'; 'P4'; 'P5'; 'P6'};
        % Retrofitted unit capacities (MW): Huadian Jiangling 660 (GPPD whole-plant 660, 2017), Huaneng Jingmen 2×350 (GPPD 700, 2014), Huadian Changde 1×660
        % (whole-plant 2×660, 2015), Huaneng Yueyang Phase III 1×600 (whole-plant 2524, Phase III 2011 [to verify]), China Resources Puqi 1×1000 class (whole-plant 2600,
        % capacity-weighted commissioning year 2011 [unit year to verify]), CHN Energy Jiujiang 1×1000 (whole-plant 2104, 2018); one unit per plant is a scenario choice, totaling 4620 MW
        plantPmax = [660; 700; 660; 600; 1000; 1000];
        plantYear = [2017; 2014; 2015; 2011; 2011; 2018];   % Retrofitted unit commissioning years (GPPD; P4 and P5 to verify)
        stationNames = {'R1'; 'R2'; 'R3'};
        stationPred = [1700; 1700; 1700];                % MW, scenario parameter (same scale calibration as full)
        hubNames = {'H1'; 'H2'};
        p.re.capW = 18000;                               % MW, scenario parameter; prepareRealData converts using observed capacity factors (rescaleCap)
        p.re.capS = 12000;
        p.load.mean = 6000;                              % MW, scenario parameter: share of Central China load served by the system
        p.backup.pmax = 2400;                            % MW, scenario parameter: other dispatchable resources (other regional units or imports)
        % p.site: node names and approximate coordinates (F01 map, F06 row labels); lab gives map-label offsets from nodes (degrees).
        % Coordinates: R near banner/county seats; P3/P4/P5 from Wikipedia power-station lists; others (H1, H2, P1, P2, P6) are approximate county/city locations.
        p.site = struct( ...
            'id',   {'R1', 'R2', 'R3', 'H1', 'H2', 'P1', 'P2', 'P3', 'P4', 'P5', 'P6'}, ...
            'short', {'乌审旗', '靖边', '杭锦旗', '荆州江陵枢纽', '岳阳华容枢纽', '华电江陵', '华能荆门', '华电常德', ...
                      '华能岳阳', '华润蒲圻', '国能九江'}, ...
            'lab',  {[-0.75, 0], [-0.75, -0.15], [-0.75, 0.15], [0.45, -0.40], [0.30, 0.45], [-0.45, -0.30], ...
                     [-0.45, 0.25], [-0.40, -0.25], [0.10, -0.45], [0.35, 0.30], [0.30, 0.35]}, ...
            'name', {'乌审旗（浩勒报吉南附近）', '靖边（榆林）', '杭锦旗（库布其）', '荆州江陵煤炭铁水联运储配基地', ...
                     '岳阳华容铁水联运基地', '华电江陵电厂 660 MW（2017）', '华能荆门热电 2×350 MW（2014）', ...
                     '华电常德电厂 1×660 MW（共 2×660，2015）', '华能岳阳电厂三期 1×600 MW', ...
                     '华润电力蒲圻电厂 1×1000 MW 级', '国能九江电厂 1×1000 MW（2018）'}, ...
            'lat',  {38.60, 37.60, 39.83, 30.06, 29.70, 30.0912, 31.0582, 29.0310, 29.4498, 29.6653, 29.8266}, ...
            'lon',  {108.84, 108.80, 108.73, 112.50, 112.85, 112.3106, 112.2487, 111.7000, 113.1623, 113.8734, 116.3760});
        % Schematic map routes (F01; polylines use approximate coordinates of intermediate cities, not actual route vectors)
        p.siteLines = struct('name', {'浩吉铁路（示意走向）', '长江'}, 'style', {'rail', 'river'}, ...
            'lon', {[108.62, 108.80, 109.49, 110.50, 111.20, 112.53, 112.12, 112.20, 112.24, 112.22, 112.56, 113.10, ...
                     113.52, 114.20, 114.98], ...
                    [111.30, 111.80, 112.25, 112.43, 112.40, 112.88, 113.15, 113.47, 113.90, 114.30, 114.88, 115.50, ...
                     116.00, 117.00, 118.40, 119.50, 120.40, 121.30]}, ...
            'lat', {[38.93, 37.60, 36.60, 35.40, 34.77, 32.99, 32.01, 31.03, 30.42, 30.05, 29.53, 29.30, 28.85, 28.00, ...
                     27.11], ...
                    [30.62, 30.40, 30.30, 30.02, 29.72, 29.82, 29.45, 29.82, 30.15, 30.58, 30.40, 29.90, 29.75, 30.50, ...
                     31.40, 32.20, 31.90, 31.50]});
    otherwise
        error('params_default:case', 'Unknown case %s; supported cases are smoke, full and haoji.', caseName);
end
nP = numel(plantNames);
nR = numel(stationNames);
nH = numel(hubNames);

%% 2 Physical constants
p.iron.hFe = 2.05;                % MWh/t, iron heating value (LHV) [9]
p.iron.oxMassRatio = 159.69 / 111.69;  % t(Fe2O3)/t(Fe), actual oxide mass to iron-equivalent mass ratio, used only for freight accounting
p.iron.price = 3000;              % CNY/t, iron powder unit price: initial filling can use hydrogen-reduced iron ore; 62%-grade ore costs approximately USD 100/t (Midrex 2024 statistics),
%                                   equivalent to about CNY 1150 per tonne of iron, plus about CNY 1500 for initial reduction electricity, totaling about CNY 2700; use 3000 including processing [derived from literature]
p.h2.lhvKWhPerKg = 33.33;         % kWh/kg, hydrogen LHV

%% 3 Retrofitted thermal plants (vector order follows plantNames)
p.plant.names = plantNames;
p.plant.pmax = plantPmax;                         % MW
p.plant.pmin = 0.30 * plantPmax;                  % MW, minimum technical output: approximately 30% rated load after flexibility retrofits of existing units (NDRC Operation [2021] No. 1519), literature
p.plant.ramp = 0.50 * plantPmax;                  % MW/h, ramp rate (conservative scenario value; nonbinding in daily dispatch)
p.plant.etaSt = 0.42 * ones(nP, 1);               % Steam-cycle efficiency 0.40–0.45 [5], [to verify]
if strcmp(caseName, 'haoji')
    % Typical net generation efficiency by unit class, η = 0.1229/b (b is net coal consumption in kg/kWh): ultra-supercritical 1000 MW class b ≈ 0.275, 660 MW class
    % b ≈ 0.285, supercritical 600/350 MW class b ≈ 0.300; national mean 0.3055 (2020, NDRC Operation [2021] No. 1519) [actual values for each plant to verify]
    p.plant.etaSt = [0.431; 0.410; 0.431; 0.410; 0.447; 0.447];
end
p.plant.loss = 0.005 * ones(nP, 1);               % Per-cycle particle loss ℓ_i: electrostatic/baghouse collection efficiency > 99.5%; use 0.5% including handling and reduction attrition [scenario]
p.plant.betaMax = 0.20 * ones(nP, 1);             % Maximum ammonia co-firing fraction β̄_i: 10%–35% co-firing demonstrated at Wanneng Tongling's 300 MW unit (2023-04) and ammonia co-firing trials at CHN Energy Taishan's
%                                                   600 MW unit (2023-12); use 20% [literature: China Energy News, 2024-07-29]
p.plant.cop = 25 * ones(nP, 1);                   % CNY/MWh, variable O&M cost c^op_i (excluding fuel) [scenario]
p.plant.capFeDays = 30;                           % Iron powder bin capacity = capFeDays × full-output daily iron burn (soft constraint), [scenario: design parameter]
p.plant.capOxDays = 30;                           % Oxide bin capacity = capOxDays × full-output daily iron burn (soft constraint), [scenario: design parameter]
p.plant.safetyDays = 1.0;                         % Safety iron inventory I̲^Fe_i = safetyDays × full-output daily iron burn, [scenario: design parameter]
%   Derived quantities capFe, capOx, safetyFe (t) are calculated by deriveParams
p.plant.remainLife = 15 * ones(nP, 1);            % Years, remaining life (smoke/full cases, PLACEHOLDER; haoji uses commissioning years, see below)
p.plant.newCapex = 3500;                          % CNY/kW, unit capital cost of new coal-fired plants: at 2021 prices, approximately 3700 for 2×660 MW and
%   3373 CNY/kW for 2×1000 MW (China Electric Power Planning & Engineering Institute, Reference Cost Indicators for Limit Design of Thermal Power Projects, 2021 prices; cited by Guosen Securities, 2022-09)
p.plant.retrofitFrac = 0.10;                      % Retrofit investment as a fraction of new-build investment [9] (expert interview estimate)
p.plant.bookValueFrac = 0.40 * ones(nP, 1);       % Remaining book value at retirement as a fraction of new-build investment (smoke/full, PLACEHOLDER)
if strcmp(caseName, 'haoji')
    % Straight-line allocation over a 30-year design life to early retirement in 2035 (consistent with national-level n.coal.life and n.coal.retireYear) [scenario]
    p.plant.commYear = plantYear;
    p.plant.remainLife = max(1, plantYear + 30 - 2035);
    p.plant.bookValueFrac = p.plant.remainLife / 30;
end

%% 4 Renewable-side reduction stations
p.station.names = stationNames;
p.station.pRedMax = stationPred;                  % MW, maximum total electrolysis + reduction power
p.station.kappa = 1.04 * ones(nR, 1);             % MWh_H2/MWh_Fe, reduction hydrogen consumption: recycle dewatered shaft-furnace top gas (standard hydrogen direct reduction process), including heating [34];
%                                                   stoichiometric 0.88 (54.1 kg H2/t Fe); electrolyzer makeup hydrogen approximately 59 kg/t (Bhaskar et al. 2020, Energies 13, 758),
%                                                   equivalent to 0.96; consistent with green-ammonia hydrogen accounting using synthesis-loop recycling. Conservative scenario 1.61 (no recycling, hydrogen combustion heating) [9,33]
p.station.etaEl = 0.65 * ones(nR, 1);             % Electrolysis efficiency (LHV): alkaline electrolysis systems 60%–65% (Enagás Hydrogen Technology Observatory, 2025-12), literature;
%                                                   sensitivity 0.70 (improved post-2030 level)
p.station.epsAux = 0.06 * ones(nR, 1);            % MWh_el/t_Fe, auxiliary electricity consumption for reduction [9]
p.station.capFeDays = 30;                         % Iron powder bin capacity = capFeDays × daily reduction capacity, [scenario: design parameter]
p.station.capOxDays = 60;                         % Oxide bin capacity = capOxDays × daily reduction capacity, [scenario: design parameter]
p.station.safetyDays = 0.5;                       % Safety oxide inventory S̲^Ox_j = safetyDays × daily reduction capacity, [scenario: design parameter]
%   Derived quantities rhoMax (t/d, reduction capacity ρ̄_j = p̄^red_j·24 / e^red_j), capFe, capOx, and safetyOx (t) are calculated by deriveParams
p.station.capexRedPerKwFe = 7000;                 % CNY/kW_Fe, reduction plant investment: 898 €/kW_Fe [9], converted at approximately 7.7 CNY/EUR in 2024, literature
p.station.capexElPerKw = 6400;                    % CNY/kW, electrolyzer capital cost: USD 600–1200/kW for manufacture and installation in China in 2024 (IEA Global
%                                                   Hydrogen Review 2025); use midpoint 900 × 7.1217 (2024 average exchange rate, National Bureau of Statistics), literature
p.station.life = 25;                              % Years [scenario]

%% 5 Hubs
p.hub.names = hubNames;
p.hub.capFe = 3.0e5 * ones(nH, 1);                % t, [scenario: design parameter]
p.hub.capOx = 3.0e5 * ones(nH, 1);                % t, [scenario: design parameter]

%% 6 Transport, closed-loop residence time, and iron makeup
p.transport.railCost = 0.12;                      % CNY/(t·km), rail freight rate 0.10–0.15, [to verify]
p.transport.waterCost = 0.03;                     % CNY/(t·km), water freight rate, PLACEHOLDER
p.transport.uhvCostPerKwh = 0.08;                 % CNY/kWh, UHV transmission unit cost (for E6 comparison), [to verify]
p.transport.uhvCostPer1000km = 0;                 % CNY/kWh per thousand km, distance-dependent UHV cost component (E6), PLACEHOLDER
if strcmp(caseName, 'haoji')
    p.transport.railCost = 0.18;                  % CNY/(t·km), Haoji segment freight rates 0.174–0.2024 (Industry Information Network, 2019); use midpoint [unit basis to verify]
    p.transport.railCostRange = [0.174, 0.2024];  % CNY/(t·km), segment freight-rate range (F14 shaded band)
    p.transport.waterCost = 0.025;                % CNY/(t·km): Yangtze coal and metal-ore route freight rates, Nanjing–Wuhan 14.2 CNY/t, Zhenjiang–Wuhan 12.8 CNY/t
    %                                               (Ministry of Transport Yangtze Shipping Freight Index, 2023-04, approximately 0.018–0.026), literature
    p.transport.uhvCostPerKwh = 0.0701;           % CNY/kWh, Jiuquan–Hunan ±800 kV transmission tariff (NDRC Price [2018] No. 684; 6.5% line losses accounted for separately)
end
p.loop.dwellPlant = 0;                            % d, no additional in-plant queue in the daily environment; nonzero values are stored only in Tl.reference
p.loop.dwellStation = 0;                          % d, no additional in-station queue in the daily environment; nonzero values serve only as hypothetical references
p.loop.tRed = 0;                                  % d, reduction energy/power constraints are already enforced; conversion finishes within the day, with no additional multiday queue
p.loop.hMode = 'mean';                            % H uses the throughput-weighted mean ('mean') or maximum ('max')
p.makeup.reserveFrac = 0;                         % Initial virtual-reserve inventory as a fraction of c (default 0: same-day losses enter V and are immediately replenished by an equal amount,
%                                                   V ≡ 0, so all c is circulating iron, consistent with the circulating-iron accounting convention in Eq. (20))
p.init.feSplit = [0.70, 0.20, 0.05, 0.05];        % Deterministic initialization: iron fractions at plants/reduction stations/hubs/pipelines
p.init.oxSplit = [0.10, 0.80, 0.05, 0.05];        % Deterministic initialization: oxide fractions at plants/reduction stations/hubs/pipelines

%% 7 Carrier aging module (PLACEHOLDER parameters: quantitative experimental data on reactivity decay after repeated iron combustion–reduction cycles are unavailable; disabled in the paper's haoji case)
p.aging.enable = ~strcmp(caseName, 'haoji');     % Quantitative cycle-aging data are unavailable: disabled for the paper case (haoji), retained in smoke tests to exercise the code
p.aging.decayPerCycle = 0.002;                    % Quality-index decrement per combustion–reduction cycle
p.aging.floor = 0.85;                             % Minimum quality index
p.aging.aEta = 0.30;                              % η_eff = η·(1 − aEta·(1 − g))
p.aging.aKappa = 0.30;                            % κ_eff = κ·(1 + aKappa·(1 − g))

%% 8 Costs and prices
p.cost.piCur = 50;                                % CNY/MWh, curtailment penalty π^cur (dispatch preference term, excluded from economic comparisons) [scenario]
p.cost.piShed = 1.0e4;                            % CNY/MWh, unserved-load penalty π^shed (10 CNY/kWh, a penalty function for reliability constraints; unserved energy
%                                                   and supply interruption events are also reported directly, and conclusions do not depend on this value) [scenario]
p.cost.cHold = 0.02;                              % CNY/(t·d), storage cost c^hd, [scenario: design parameter]
p.cost.cMk = p.iron.price;                        % CNY/t, iron makeup cost c^mk
% Ammonia co-firing electricity cost (physical derivation): each MWh_e requires 3.6/(η̄·18.6) t ammonia (ammonia LHV 18.6 GJ/t); each t ammonia contains 177.6 kg hydrogen;
% non-hydrogen costs (synthesis and air separation) are approximately 850 CNY/t, inferred from domestic conventional ammonia mean price < 3000 CNY/t (China Energy News, 2024-07-29) minus 177.6 kg × 12 CNY/kg
% for coal-based hydrogen [derived from literature]
tNH3 = 3.6 / (mean(p.plant.etaSt) * 18.6);
p.cost.nh3Base = 850 * tNH3;                      % CNY/MWh_e
p.cost.nh3PerH2 = 177.6 * tNH3;                   % CNY/MWh_e per CNY/kg hydrogen price
p.cost.overflowPenalty = 20;                      % CNY/(t·d), storage overflow penalty (soft constraint), [scenario: design parameter]
p.cost.redIncentive = 1;                          % CNY/MWh, reduction-priority coefficient in inner dispatch (dispatch rule, excluded from actual cost)
p.backup.fuelCost = 300;                          % CNY/MWh: fuel cost of other regional coal generation; Huaneng International's 2024 domestic thermal-power fuel cost per electricity sold was 300.31 CNY/MWh, literature
p.backup.ef = 0.8325;                             % tCO2/MWh: national fossil-fuel electricity CO2 emission factor (2022; Ministry of Ecology and Environment and National Bureau of Statistics, 2024-12-26), literature

%% 9 Weather and load processes (Markov switching + AR(1))
w = struct();
switch sizeName
    case 'smoke'
        w.Y = 2;
        w.train = 1;
        w.val = 1;                 % Smoke tests use few years, so validation reuses training years
        w.test = 2;
    case 'full'
        w.Y = 30;
        w.train = 1:20;            % haoji: 1995–2014 (chronological split to avoid information leakage)
        w.val = 21:25;             % haoji: 2015–2019
        w.test = 26:30;            % haoji: 2020–2024
end
w.source = 'synthetic';            % 'synthetic' or 'csv' (see readWeatherCSV; prepareRealData sets 'csv' for haoji)
w.csvFile = '';
w.csvLastIsTail = false;           % If true, the final CSV year is used only as the preceding year's tail
w.regLow = 0.6;                    % Observed-weather regime thresholds (classifyRegime): daily wind/solar energy divided by seasonal baseline < regLow denotes low wind/solar
w.regHigh = 1.3;                   % > regHigh denotes surplus
w.daysPerYear = 365;
w.tailDays = 200;                  % Additional tail days generated each year for forecasts, scenario windows, and segment extraction
% The following synthetic-weather parameters apply only to smoke/full; fitWeatherModel re-estimates and overrides them using ERA5 training years for haoji
w.pLow = 0.03;                     % Normal → low-wind/solar transition probability, PLACEHOLDER
w.pSur = 0.05;                     % Normal → surplus transition probability, PLACEHOLDER
w.qLow = 0.80;                     % Low-wind/solar persistence probability q (mean duration 5 d), PLACEHOLDER
w.qSur = 0.75;                     % Surplus persistence probability, PLACEHOLDER
w.P = [1 - w.pLow - w.pSur, w.pLow, w.pSur; 1 - w.qLow, w.qLow, 0; 1 - w.qSur, 0, w.qSur];
w.mW = [1.00, 0.25, 1.50];         % Wind multipliers for the three states (1 normal, 2 low wind/solar, 3 surplus), PLACEHOLDER
w.mS = [1.00, 0.60, 1.15];         % Solar PV multipliers for the three states, PLACEHOLDER
w.cfW0 = 0.32; w.cfWamp = 0.08; w.cfWpeak = 20; w.cfWmax = 0.95;
w.cfS0 = 0.17; w.cfSamp = 0.05; w.cfSpeak = 172; w.cfSmax = 0.60;
w.phiW = 0.5; w.sigW = 0.20;
w.phiS = 0.4; w.sigS = 0.12;
w.phiL = 0.6; w.sigL = 0.02;
w.lAmp1 = 0.08; w.lPeak1 = 15; w.lAmp2 = 0.05; w.lPeak2 = 200;
w.carbonRange = [60, 200];         % CNY/tCO2, randomized annually, PLACEHOLDER (see below for haoji)
w.h2Range = [12, 35];              % CNY/kg: lower bound is approximately 12 CNY/kg for coal-based hydrogen in central/western China; upper bound is approximately the Yangtze River Delta clean-hydrogen delivered price of 34.3 CNY/kg
%                                    (Shanghai Metals Market, SMM China hydrogen price analysis, 2026-08), literature
% Typical daily profiles (hourlyProfiles)
w.shapeWAmp = 0.15; w.shapeWPeak = 4;            % Intraday wind profile: 1 + a·cos(2π(t − t0)/24)
w.dayLen0 = 12; w.dayLenAmp = 3;                 % Daylight duration h
w.solarNoon = 12;                                % Solar PV generation centroid time (h, Beijing time; estimated by fitWeatherModel for observed data)
w.loadDayAmp = 0.15; w.loadNightDip = 0.10; w.loadEveAmp = 0.05; w.loadEvePeak = 20; w.loadEveWidth = 2;
if strcmp(caseName, 'haoji')
    % National carbon market traded 189 million t for CNY 18.114 billion in 2024 (mean approximately 95.9 CNY/t; Ministry of Ecology and Environment, 2025-01); interval is a scenario assumption
    w.carbonRange = [60, 120];
    % ERA5 observed-data configuration (prepareRealData)
    e = struct();
    e.url = 'https://archive-api.open-meteo.com/v1/archive';
    e.model = 'era5';
    e.timezone = 'Asia/Shanghai';
    e.vars = {'wind_speed_100m', 'temperature_2m', 'surface_pressure', 'shortwave_radiation', ...
        'direct_radiation', 'diffuse_radiation'};
    e.years = 1995:2024;           % Model years (30 years: training 1995–2014, validation 2015–2019, testing 2020–2024)
    e.tailYear = 2025;             % Used only as the forecast tail for 2024
    e.dataDir = fullfile(projRoot, 'data_real', 'era5');
    e.pause = 2;                   % s, request interval (Open-Meteo's free API is rate-limited)
    % Renewable sites on the reduction side (approximate coordinates near banner/county seats); windTarget is provincial/regional 2019 wind utilization hours /(1 − curtailment rate), i.e., available generation hours
    % without curtailment (National Energy Administration, 2020-02-28: Inner Mongolia 2305 h, 7.1% curtailed; Shaanxi 1931 h, 0.6% curtailed), consistent with national-level accounting
    e.reSites = struct('name', {'uxin', 'jingbian', 'hangjin'}, 'lat', {38.60, 37.60, 39.83}, ...
        'lon', {108.84, 108.80, 108.73}, 'windTarget', {2305 / (1 - 0.071), 1931 / (1 - 0.006), 2305 / (1 - 0.071)}, ...
        'pvTarget', {NaN, NaN, NaN}, ...
        'windWeight', {1, 1, 1}, 'pvWeight', {1, 1, 1});
    % Load-side temperature sites (Wuhan, Changsha, Nanchang), weighted by the three provinces' 2019 total electricity consumption (GWh, = renewable consumption/renewable share,
    % National Energy Administration New Energy [2020] No. 31)
    e.loadSites = struct('name', {'wuhan', 'changsha', 'nanchang'}, 'lat', {30.59, 28.23, 28.68}, ...
        'lon', {114.31, 112.94, 115.86}, 'weight', {72100 / 0.325, 82800 / 0.444, 39200 / 0.255});
    e.windBiasCorrect = true;      % Correct ERA5 wind-speed bias using official utilization hours
    e.windCalYear = 2019;          % Calibration year (same statistical year as windTarget; within validation, with no test years used)
    % The following generic wind/solar conversion parameters are typical of multi-megawatt onshore turbines and crystalline-silicon modules; annual wind energy is bias-corrected to official statistics,
    % so these parameters affect only intraday and interday distributions [method parameters]
    e.windVin = 3;                 % m/s, cut-in wind speed
    e.windVr = 12;                 % m/s, rated wind speed
    e.windVout = 25;               % m/s, cut-out wind speed
    e.windLoss = 0.10;             % Wake, availability, and in-farm electrical losses (literature commonly uses 0.10–0.15)
    e.pvTilt = NaN;                % Fixed tilt (°); NaN uses the optimal-tilt fit from Jacobson & Jadhav (2018, Solar Energy 169:55)
    e.pvAlbedo = 0.20;             % Surface albedo (up to 0.3 for sandy ground)
    e.pvNOCT = 45;                 % °C, nominal operating cell temperature
    e.pvGamma = -0.0035;           % 1/K, power temperature coefficient (approximately −0.0034 to −0.0040 for crystalline-silicon modules)
    e.pvPR = 0.85;                 % Performance ratio (excluding temperature losses)
    e.loadFile = '';               % Optional: observed daily-load CSV (columns year, day, load); if nonempty, replaces the temperature model
    e.loadCoolBase = 25;           % °C, cooling reference temperature [scenario]
    e.loadCoolCoef = 0.03;         % Cooling-load increase per °C (literature range approximately 0.02–0.04) [scenario]
    e.loadHeatBase = 12;           % °C, heating reference temperature [scenario]
    e.loadHeatCoef = 0.015;        % Heating-load increase per °C (literature range approximately 0.01–0.02) [scenario]
    e.rescaleCap = true;           % Rescale wind/solar capacity to match the synthetic case's mean annual wind/solar energy over training years
    w.era5 = e;
end
p.weather = w;

%% 10 Forecasters
p.forecast.mode = 'conditional';   % 'conditional' (Markov conditional expectation), 'noisyTruth' (AR(1) multiplicative error), 'oracle'
p.forecast.sigma0 = 0.05;          % noisyTruth: first-day error standard deviation
p.forecast.growth = 0.03;          % noisyTruth: linear growth rate of standard deviation with forecast horizon
p.forecast.rho = 0.7;              % noisyTruth: error AR(1) coefficient
p.forecast.Hmax = 40;              % d, maximum precomputed forecast horizon
p.forecast.window3 = 3;            % d, days summed in the state's short-window forecast

%% 11 Statistical estimation (critical circulating mass, event risk)
p.stats.dQuantile = 1.0;           % D_max and U_max use duration quantiles (1 means maximum)
p.stats.deltaQuantile = 1.0;       % δ^D and δ^U use daily net-consumption quantiles (1 means maximum)
p.stats.flux = 'must';             % Φ̄ definition: 'must' (mean required iron burn)
p.stats.bootB = 1000;              % Bootstrap repetitions
p.stats.epsRisk = 0.05;            % Acceptable risk ε for risk-calibrated critical mass
p.stats.cNominalMode = 'eps';      % Nominal data-collection mass: 'eps' uses M_crit(ε), 'crit' uses M_crit

%% 12 Policy library and data collection
switch sizeName
    case 'smoke'
        p.policy.nLhs = 0;         % Number of Latin-hypercube supplemental policies in each agent's sublibrary
        p.data.nTransitions = 1.2e4;
        p.data.episodeLen = 60;
        p.data.blockEpisodes = 100; % Resume support: episodes per data-collection block (save each completed block; does not affect the data itself)
    case 'full'
        p.policy.nLhs = 4;
        p.data.nTransitions = 1.0e6;
        p.data.episodeLen = 120;
        p.data.blockEpisodes = 500;
end
p.policy.commitMargin = 1.05;      % Unit-commitment margin relative to peak deficit
p.policy.burnSlack = 0.05;         % Hourly allocation margin for the iron-burn cap
p.policy.minCoverEnum = 10;        % Enumerate minimum-output coverage when the number of plants is at most this value; otherwise use greedy selection
p.policy.ranges.kRes = [0, 25];    % Plant reserves (low-wind/solar days)
p.policy.ranges.band = [1, 6];     % Plant reserve transition band (low-wind/solar days)
p.policy.ranges.thNH3 = [0, 1];    % Ammonia activation threshold (fraction of reserve target)
p.policy.ranges.kapRho = [0.5, 1]; % Planned reduction fraction at reduction stations
p.policy.ranges.kOx = [0, 20];     % Station oxide target (surplus days)
p.policy.ranges.omega = [2, 25];   % Logistics replenishment target for plants (low-wind/solar days)
p.policy.ranges.psi = [0.3, 1];    % Return-shipment fraction
p.policy.ranges.hubDays = [0, 5];  % Hub turnover inventory (days)
p.policy.ranges.fwd = [0, 1.5];    % Forward replenishment coefficient (multiple of predicted required iron burn over the next H days)
p.policy.epsExplore = 0.30;        % Action perturbation probability ε_explore
p.policy.perturbSigma = 0.30;      % Log standard deviation of multiplicative perturbations
p.policy.flipProb = 0.05;          % Probability of flipping unit-on and ammonia co-firing states
p.policy.addProb = 0.05;           % Probability of an additional random shipment request
p.policy.addFrac = 0.10;           % Maximum additional request as a fraction of link capacity
p.policy.switchDays = [10, 30];    % Behavior-policy switching period (d)
p.policy.alignedProb = 0.5;        % Probability of selecting a joint behavior policy with the same prototype for all agents
p.data.cRange = [0.3, 1.5];        % Sampling range for total circulating iron mass relative to cNominal (when cNominal is scalar)
p.data.cCover = [0.9, 1.05];       % runExperiments samples c over the absolute interval [0.9·c_min, 1.05·c_max], covering the E2 grid
p.data.socRange = [0.2, 0.9];      % Initial state-of-charge range
p.data.cNominal = NaN;             % Set by runExperiments using criticalMass
p.data.valFrac = 0.1;              % Validation-year data volume as a fraction of training data volume
p.data.chunkCols = 2.0e5;          % Columns per saved dataset block
p.data.useParfor = false;          % Parallel computation (requires Parallel Computing Toolbox); serial by default, with identical results

%% 13 CTDF-WM
c = struct();
switch sizeName
    case 'smoke'
        c.width = 128; c.nBlocks = 2; c.dT = 32; c.dCond = 128; c.batch = 128; c.lr = 3e-4; c.ema = 5e-3;
        c.stepsPerStage = 100; c.K = 16; c.nRandCand = 4; c.diagEvery = 50; c.snapEvery = 20;
        c.nMicro = 4;                   % Microbatch count for gradient-variance diagnostics
        c.lambdaGrid = [0, 1, 10];      % Validation hyperparameter grid
        c.ckptEvery = 50;               % Training resume: save checkpoints every ckptEvery steps (also at the end of each γ stage; does not affect training results)
    case 'full'
        c.width = 512; c.nBlocks = 3; c.dT = 128; c.dCond = 512; c.batch = 1024; c.lr = 1e-4; c.ema = 1e-3;
        c.stepsPerStage = 5.0e4; c.K = 128; c.nRandCand = 28; c.diagEvery = 1000; c.snapEvery = 2000;
        c.nMicro = 8;
        c.lambdaGrid = [0, 0.3, 1, 3, 10];
        c.ckptEvery = 5000;
end
c.wd = 1e-3;                        % AdamW weight decay
c.beta1 = 0.9; c.beta2 = 0.999; c.epsAdam = 1e-8;
c.gradClip = 1.0;
c.gammaStages = [0.8, 0.9, 0.95, 0.99];
c.useGammaCurriculum = true;
c.nOde = 10;                        % Midpoint-method steps
c.alphaDir = 1.0;                   % Dirichlet concentration parameter
c.useNullSpaceProj = true;
c.useTerminalProj = true;
c.sourceType = 'dirichlet';         % 'dirichlet' or 'gaussian'
c.maxSnaps = 6;                     % Number of target-network snapshots saved for empirical distribution-contraction checks
c.lambda = 1.0;                     % Risk weight λ (tuned on validation data and written back by runExperiments)
c.varthetaDays = 0.5;              % ϑ = varthetaDays × mean net iron consumption on low-wind/solar days (t), averaged after allocation by plant shares
c.precision = 'single';
c.useGPU = 'auto';
c.gpiMode = 'central';              % 'central' or 'distributed'
p.ctdf = c;

%% 14 Stochastic MPC
switch sizeName
    case 'smoke'
        p.mpc.S = 3;
        p.mpc.tune = false;         % No hyperparameter tuning for smoke tests
    case 'full'
        p.mpc.S = 20;
        p.mpc.tune = true;          % Tune S and horizon on the validation set
end
p.mpc.tuneS = [10, 20];             % Validation tuning grid: scenario counts
p.mpc.tuneHorizon = [1.5, 2, 3];    % Validation tuning grid: horizon multipliers (H_MPC = multiplier × T_loop)
p.mpc.horizonFactor = 2;            % H_MPC = horizonFactor × T_loop (≥ T_loop + buffer)
p.mpc.Hf = 7;                       % d, use the shared forecaster for the first Hf days, then training-year scenario windows
p.mpc.periods = 4;                  % Periods per day (6 h each)
p.mpc.gamma = 0.99;                 % Daily cost discount within the horizon
p.mpc.burnSlack = 0.10;             % Margin when converting the first-day iron-burn plan into an iron-burn cap
p.mpc.commitFrac = 0.5;             % Commit the unit if first-day planned energy is at least commitFrac × minimum daily generation (rounding rule for the linear relaxation)
p.mpc.terminalFrac = 1.0;           % Penalize terminal iron below terminalFrac × initial iron at its energy value (terminalMode = 'shortfall')
p.mpc.terminalMode = 'shortfall';   % 'shortfall' (terminal shortfall penalty) or 'value' (credit final-day iron and oxide at inventory values; see stochasticMPC)
p.mpc.terminalNet = false;           % Whether inventory values deduct logistics costs to deliver material to its point of use (mpcSetup)
p.mpc.ironValueMult = 1;            % Inventory-value multiplier m (terminalMode = 'value'; tuned on validation data for the paper case)
p.mpc.oxValueFrac = 0.5;            % Oxide inventory value as a fraction of iron value
p.mpc.doyWindow = 15;               % d, seasonal-matching half-width for scenario windows
p.mpc.solver = 'auto';              % 'gurobi', 'yalmip', 'linprog', or 'auto'

%% 15 Inner dispatch and power grid
p.inner.solver = 'auto';            % 'auto'、'gurobi'、'yalmip'、'linprog'
p.inner.bigM = 1e9;                 % Large constant used when relaxing ramp constraints
p.grid.useDCPF = false;             % If true, add PTDF line constraints using regional nodes
p.grid.zones = {'all'};             % Region names; map plants and stations to regions using column 3 of p.net.nodes
p.grid.lines = zeros(0, 4);         % [origin region number, destination region number, reactance x(p.u.), capacity Fmax(MW)]
p.grid.slack = 1;
p.grid.reShare = 1;                 % Regional wind/solar generation shares
p.grid.loadShare = 1;               % Regional load shares
p.grid.backupShare = 1;             % Regional backup-capacity shares

%% 16 Retrofit and retirement counterfactuals
p.retire.type = 'h2';               % 'h2' (hydrogen turbine + hydrogen storage) or 'battery' (4 h battery)
p.retire.h2.capexP = p.station.capexElPerKw + 3000;   % CNY/kW: electrolyzer (same as reduction stations) + hydrogen turbine at 3000 CNY/kW [hydrogen turbine to verify]
p.retire.h2.capexE = 30 * 7.1217 / 33.33;      % CNY/kWh_H2: salt-cavern range USD 20–40/kg; use 30 (Burke et al. 2024; Yingcheng and Qianjiang, Hubei, have suitable salt-cavern conditions), literature
p.retire.h2.etaCharge = p.station.etaEl(1);    % Electricity-to-hydrogen efficiency, same as reduction-station electrolyzers
p.retire.h2.etaDischarge = 0.40;    % Hydrogen-to-electricity efficiency: the alternative has low utilization, so use 0.40 for a simple-cycle turbine, consistent with its 3000 CNY/kW capital cost
                                     % (combined-cycle approximately 0.55–0.60, capital cost approximately 4500 CNY/kW) [scenario]
p.retire.h2.real = struct('on', true, ...       % Alternative operating constraints under equal information, comparable to unit and material constraints in the retrofit scenario
    'turbMin', 0.3, ...                         % Hydrogen turbine minimum stable load (stability limit for low-NOx combustion) [scenario]
    'startCost', 200, ...                       % CNY/MW per start, turbine startup cost [scenario]
    'elMin', 0.2, ...                           % Minimum alkaline-electrolyzer load [scenario]
    'wdDays', 10, 'injDays', 20, ...            % Days to withdraw/inject a full salt-cavern inventory (withdrawal/injection rate limits) [scenario]
    'compLoss', 0.016);                         % Injection compression energy as a fraction of hydrogen energy (approximately 1.6% for 60→200 bar, Neuman & Esser), literature
p.retire.h2.hours = 168;            % h, hydrogen-storage duration (alternative capacity matched by EUE; duration is a scenario assumption) [scenario]
p.retire.battery.capexP = 300;      % CNY/kW, converter and grid connection [scenario]
p.retire.battery.capexE = 500;      % CNY/kWh: 2024 winning LFP storage DC-side bids 0.435–0.495 CNY/Wh (China Energy News, 2024-08-19), literature
p.retire.battery.etaCharge = 0.94;
p.retire.battery.etaDischarge = 0.94;
p.retire.battery.hours = 4;
% 100 h long-duration storage (metal–air batteries such as iron–air): energy cost approximately USD 20/kWh and round-trip efficiency approximately 40% are developer targets [to verify]
p.retire.ldes100.capexP = 1500;     % CNY/kW [scenario]
p.retire.ldes100.capexE = 150;      % CNY/kWh [to verify]
p.retire.ldes100.etaCharge = 0.65;
p.retire.ldes100.etaDischarge = 0.65;
p.retire.ldes100.hours = 100;
p.retire.altTypes = {'battery', 'ldes100'};   % Additional alternatives calculated in E1 (rows of F17)
% Supplementary E6 transport-economics accounting: recover UHV line investment at actual utilization hours (tariff corresponds to design utilization); oxide returns use empty backhaul vehicles
p.retire.e6.uhvRefHours = 5000;     % h, line utilization hours corresponding to the UHV transmission tariff [scenario]
p.retire.e6.uhvHours = 2000;        % h, annual line utilization when providing seasonal firm supply [scenario]
p.retire.e6.backhaulFrac = 0.5;     % Oxide backhaul tariff as a fraction of the loaded-vehicle tariff (empty returning vehicles on dedicated coal railways) [scenario]
p.retire.discount = 0.06;           % Discount rate [scenario] (consistent with national-level n.r)
p.retire.lifeRep = 25;              % Years, alternative-capacity lifetime [scenario]
p.retire.opexFrac = 0.02;           % Annual O&M as a fraction of investment [scenario]
p.retire.siloCapexPerT = 50;        % CNY/t, bin investment [scenario]; national-level sensitivity uses 500
p.retire.selected = 1:nP;           % Plants included in the comparison
p.retire.eueTol = 0.01;             % Relative tolerance for matching expected unserved energy
p.retire.bisectIter = 12;
p.retire.foresightDays = 3;         % d, rolling limited-foresight days for alternatives (used by retirementForesight / diagE1acct; primary E1 results retain perfect foresight, favoring alternatives)
p.retire.waterValueGrid = [0.5, 0.8, 1, 1.2, 1.5, 2, 3];   % Candidates for stored-energy value beyond the rolling-foresight window (× backup fuel and carbon cost × η_d)
% Comprehensive accounting (e1Comprehensive): previously omitted costs and benefits, separating social-cost and investor perspectives; included symmetrically for both pathways
p.retire.acct.decomPerKw = 830;          % CNY/kW, coal-plant demolition and site remediation: mean USD 117/kW (2016) across 28 estimates in RFF (Raimi 2017), range 21–466, literature
p.retire.acct.lifeExt = 10;              % Years, life extension under low-utilization operation after retrofit [scenario]
p.retire.acct.lifeExtCapexFrac = 0.05;   % Life-extension retrofit investment as a fraction of new-build cost [scenario]
p.retire.acct.gridPerKw = 500;           % CNY/kW, grid connection, evacuation infrastructure, and siting for new alternatives [to verify]
p.retire.acct.fEl2030 = 0.5;             % 2030 electrolyzer investment relative to current cost: 1000 Nm³/h alkaline units bid above CNY 5 million/unit, projected to fall to 2–3 million (China Energy News, 2024-02-26) [scenario]
p.retire.acct.fRed2030 = 0.7;            % 2030 reduction-plant investment relative to current cost [scenario]
p.retire.acct.bufPeak = 1.5;             % Reduction capacity with hydrogen buffering = bufPeak × mean throughput [scenario]
p.retire.acct.bufDays = 7;               % Hydrogen-buffer capacity: hydrogen produced over bufDays at full electrolyzer output (salt cavern, same unit cost as p.retire.h2.capexE) [scenario]
p.retire.acct.h2Price = 20;              % CNY/kg, green hydrogen sold during surplus periods [scenario]
p.retire.acct.idleFrac = 0.5;            % Electrolyzer capacity share available for external sales during curtailment periods [scenario]
p.retire.acct.o2Price = 300;             % CNY/t, electrolysis byproduct oxygen (requires nearby users) [to verify]
p.retire.acct.heatUse = 0.3;             % Usable fraction of electrolysis waste heat [scenario]
p.retire.acct.heatPrice = 144;           % CNY/MWh_th (heating price approximately 40 CNY/GJ) [scenario]
p.retire.acct.inertiaPerKwYr = 20;       % CNY/kW·year, value of synchronous-unit rotational inertia and short-circuit capacity [scenario]
p.retire.acct.railMarginalFrac = 0.25;    % Marginal railway operating costs (traction energy, rolling-stock/track maintenance, crew) as a fraction of tariff; sensitivity 0.15–0.40:
                                          % rail costs are predominantly fixed, with variable costs approximately 20% of total (PMCG 2023 railway prime-cost estimates); Haoji construction investment is sunk,
                                          % Q1 2024 freight volume was 20.19 million t (China Daily website, 2024-03-31), annualized approximately 80 million t versus 200 million t design capacity, leaving spare capacity [scenario]
p.retire.acct.uhvKm = 1200;              % km, UHV line length for the hydrogen alternative transferring energy from western renewable bases to Central China (Ordos–Jingzhou straight-line distance approximately 1000 km) [scenario]
p.retire.acct.uhvCapexPerKwKm = 1.37;    % CNY/(kW·km): derived from Jiuquan–Hunan ±800 kV dynamic investment approximately CNY 26.2 billion, 8 GW, 2383 km [to verify]
p.retire.acct.uhvLife = 40;              % Years, UHV line lifetime [scenario]
p.retire.acct.carbon2030 = 200;          % CNY/tCO2, 2030 national carbon-market price scenario (same scenario as 2030 electrolysis and reduction costs) [scenario]
p.retire.acct.gecPrice = 5;              % CNY/MWh, green electricity certificate price: renewable-consumption obligation compliance cost (2024 certificates traded for a few CNY each) [scenario]
p.retire.acct.cushionFrac = 0.5;         % Salt-cavern cushion-gas to working-gas ratio (approximately one-third of cavern capacity is cushion gas, Neuman & Esser); cushion gas purchased once at h2Price [scenario]
p.retire.acct.coalFixedOMFrac = 0.02;    % Annual fixed O&M of retained coal units (staffing, maintenance, insurance) as a fraction of new-build cost, consistent with alternative O&M convention opexFrac [scenario]
p.retire.acct.capPrice = 165;            % CNY/kW·year, coal-power capacity tariff: fixed cost 330 CNY/kW·year, with at least 50% recovery from 2026 (NDRC Price [2023] No. 1501), literature
p.retire.acct.kappaAlt = 1.61;           % MWh_H2/MWh_Fe, conservative reduction hydrogen-consumption scenario (no tail-gas recycling, hydrogen combustion heating) [9,33]; baseline 1.04, see p.station.kappa
p.retire.acct.h2PerTFe = 0.0541;         % t H2 / t Fe, stoichiometry of hydrogen reduction of Fe2O3, literature

%% 17 Experiment settings
switch sizeName
    case 'smoke'
        p.exp.seeds = 1;
        p.exp.cGridN = 8;
        p.exp.droughtDays = 10;
        p.exp.evalDays = 60;
        p.exp.warmup = 10;
        p.exp.scaleList = [3, 6];
        p.exp.e2Methods = {'M0'};
        p.exp.gtStates = 4; p.exp.gtValStates = 2; p.exp.gtR = 4; p.exp.gtSamples = 256; p.exp.gtTcap = 100;
        p.exp.stepwiseK = 8; p.exp.stepwiseTcap = 30;
        p.exp.stepwiseTcapCtrl = 30;  % Truncation steps for M3 stepwise rollout in closed-loop decisions (E3)
        p.exp.verifyDays = 2000;
        p.exp.riskEvents = 1.0e4;
        p.exp.heatN = 3;
        p.exp.e3Methods = {'M0', 'M1', 'M2', 'M3', 'M4'};
        p.exp.e1Method = 'M0';      % Operating policy used by E1 and E6 (smoke tests use M0 to save time)
        p.exp.timingReps = 2;       % Timing repetitions per scale in E7
        p.exp.e5Scenarios = {'normal', 'drought'};
        p.exp.networkEventGap = 10;      % Inter-event gap for full-network environment checks (d)
    case 'full'
        p.exp.seeds = 1:5;
        p.exp.cGridN = 20;
        p.exp.droughtDays = 14;
        p.exp.evalDays = 365;
        p.exp.warmup = 30;
        p.exp.scaleList = [3, 6, 12, 24];
        p.exp.e2Methods = {'M0', 'M1'};
        p.exp.gtStates = 64; p.exp.gtValStates = 16; p.exp.gtR = 64; p.exp.gtSamples = 2048; p.exp.gtTcap = 600;
        p.exp.stepwiseK = 64; p.exp.stepwiseTcap = 600;
        p.exp.stepwiseTcapCtrl = 300; % M3 closed-loop truncation (truncation probability 0.99^300 ≈ 0.05; approximately half the computation of 600 steps)
        p.exp.verifyDays = 1.0e5;
        p.exp.riskEvents = 1.0e5;
        p.exp.heatN = 5;
        p.exp.e3Methods = {'M0', 'M1', 'M2', 'M3', 'M4'};
        p.exp.e1Method = 'M1';
        p.exp.timingReps = 5;
        p.exp.e5Scenarios = {'normal', 'drought', 'outage', 'stationOut'};
        p.exp.networkEventGap = 30;
end
p.exp.e3MethodSeeds = struct();     % Some E3 methods use only selected seeds (e.g., struct('M3', 1:3) when computation is limited); empty means all seeds
p.exp.outageLines = [];             % Interrupted link IDs in E3; if empty, use all reduction-station → hub railway links
p.exp.outStations = 1;              % Failed reduction-station ID in E3
p.exp.eueAbsTol = 1.0;              % MWh, absolute tolerance for matching unserved energy in E1 retirement scenarios
% E6 one-factor sensitivity (kind: 'scale' means baseline multiplier, 'value' an absolute value, 'mode' a transport mode) [scenario ranges]:
%   actual round-trip efficiency ±15% (variation from combining electrolysis efficiencies 0.60–0.70 and plant efficiencies 0.40–0.45; each end receives its square root, see applyVariant);
%   reduction hydrogen consumption 0.95 (electrolyzer makeup 59 kg/t, Bhaskar et al. 2020) to 1.61 (conservative no-recycling value [9,33]);
%   transport distance and retrofit cost ±50%; carbon price 60–200 CNY/t (from the 2024 national-market mean of approximately 96 CNY/t to 2030s expectations); hydrogen price as in h2Range
p.exp.sens = struct( ...
    'name',  {'roundtrip', 'kappa', 'mode', 'distance', 'retrofit', 'carbon', 'h2'}, ...
    'label', {'往返效率', '还原氢耗', '运输方式', '运输距离', '改造成本', '碳价', '氢价'}, ...
    'kind',  {'scale', 'value', 'mode', 'scale', 'scale', 'value', 'value'}, ...
    'lo',    {0.85, 0.95, 'rail', 0.5, 0.5, 60, 12}, ...
    'hi',    {1.15, 1.61, 'water', 1.5, 1.5, 200, 35});
p.exp.heatRoundtrip = [0.85, 1.15];  % Heatmap: actual round-trip-efficiency multiplier range
p.exp.heatTransport = [0.5, 1.5];    % Heatmap: freight-rate multiplier range
p.exp.breakevenMaxKm = 4000;         % Maximum distance in the break-even transport-distance plot (km)
p.exp.outageDays = 7;
p.exp.stationOutDays = 7;
p.exp.extremeStart = 20;            % Extreme-event start day (relative to evaluation window)
p.exp.bufferEta = [0.01, 0.05, 0.10];
p.exp.sensFactor = 0.5;             % One-factor sensitivity ±50%
p.exp.exactW1Max = 512;             % Maximum samples for exact W1
p.exp.slicedDirs = 256;             % Direction count for sliced W1
p.exp.initSOC = 0.6;                % Initial state of charge in evaluation episodes
p.exp.resultsRoot = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'results');

%% 18 Plotting
p.plot.widthIn = 7.0;               % Inches, default figure width (IEEE full double-column width approximately 7.16 inches)
p.plot.font = 'Source Han Serif SC'; % Preferred font (Source Han Serif); if unavailable, plotStyle tries Noto Serif CJK SC, SimSun, etc. in order
p.plot.fontSize = 9;
p.plot.lang = 'en';                % All figure text is English
p.plot.fontEn = 'Times New Roman'; % English font, bold on export
p.plot.exportFontSize = 18;        % Export font size (points); scale figure dimensions by export/drawing font size

%% 19 Derived parameters
p = deriveParams(p);
end
