function Dt = nf_build(res, p, outDir, nat)
%NF_BUILD 汇集正文图 2—5 所需的数据：区域实验结果 res、参数 p、设计扫描（config/design_point.mat）、
%  全国评估结果与燃煤电厂（nat，缺省时按 params_national 读取）、标准地图与 ETOPO 2022 高程。
here = fileparts(mfilename('fullpath'));            % plots/ne
plotsDir = fileparts(here);                          % plots
Dt.p = p;  Dt.res = res;

% 设计扫描（充能功率倍率 × 循环质量），与 designSelect 写入的文件一致
Dt.T = [];  Dt.design = [];
fd = fullfile(fileparts(which('params_paper')), 'design_point.mat');
if isfile(fd)
    L = load(fd);
    if isfield(L, 'T'); Dt.T = L.T; end
    if isfield(L, 'design'); Dt.design = L.design; end
else
    warning('nf_build:design', '未找到 config/design_point.mat，图 3a 跳过。');
end

% 全国评估与燃煤电厂
Dt.R = [];  Dt.coal = [];
if nargin >= 4 && ~isempty(nat) && isfield(nat, 'R')
    Dt.R = nat.R;
    if isfield(nat, 'N') && isfield(nat.N, 'coal'); Dt.coal = nat.N.coal; end
else
    try
        n = params_national();
        fn = fullfile(n.outDir, 'national_results.mat');
        if isfile(fn)
            L = load(fn, 'R');  Dt.R = L.R;
            N = natLoadInputs(n);  Dt.coal = N.coal;
        end
    catch err
        warning('nf_build:national', '全国评估结果无法读取：%s', err.message);
    end
end
if isempty(Dt.R); warning('nf_build:national', '无全国评估结果，图 4c、图 5 跳过。'); end

% 标准地图（天地图，审图号 GS(2024)0650号）与 ETOPO 2022 高程
Dt.fGeo = fullfile(plotsDir, 'geo', 'china_provinces.geojson');
[Dt.geo.polys, Dt.geo.names, Dt.geo.lines] = nf_gj(Dt.fGeo);
Dt.fDem = fullfile(plotsDir, 'geo', 'etopo_cn.nc');
Dt.dem = [];
if isfile(Dt.fDem)
    [Dt.dem.la, Dt.dem.lo, Dt.dem.z] = nf_dem(Dt.fDem);
else
    warning('nf_build:dem', '未找到高程文件 %s，地形底图改为纯色。', Dt.fDem);
end

Dt.outDir = outDir;
if ~isfolder(outDir); mkdir(outDir); end
Dt.C = struct('figDir', outDir);
Dt.st = ap_style();
Dt.col = nf_colors();
end
