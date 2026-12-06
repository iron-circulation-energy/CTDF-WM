function files = paperFigures(res, p, outDir, nat)
%PAPERFIGURES 正文图 2—6（地图、地形渲染与组图风格），由 main 的 figures 阶段调用，输出到 results/paper/<时间戳>/figures/。
%   files = paperFigures(res, p, outDir, nat)
%   res   runExperiments 的输出（e2、e3 等字段）；p 为参数；outDir 为输出目录；
%   nat   可选，struct('R', 全国评估结果, 'N', 全国输入)，缺省时按 params_national 读取。
%   图 2  浩吉—长江走廊：a 中国地形晕渲与最优路线、走廊放大；b 三维地形块与干旱期间各电厂铁裕度
%   图 3  可靠性规律：a 功率 × 循环质量失负荷热图与事件率曲线；b 各循环质量的最小铁裕度山脊图；
%         c 走廊线路运量地图；d 分省每吉瓦循环铁与循环铁量
%   图 4  干旱事件中的运行：a 电厂 × 天的铁裕度热图与逐日失负荷；b 长江中游倾斜尖峰图；c 分省自持天数与燃煤电厂
%   图 5  国家尺度：a 最优路线与改造容量；b 铁份额与保留煤电资产尖峰图；c 铁循环相对氢的成本差；d 最优路线成本领先幅度
%   图 6  稳健性：a 全国情景的平行坐标；b 蒙特卡洛还原氢耗 × 可保留煤电资产的六边形密度与分位线；
%         c 铁循环路线成本最优概率与改造投资分省地图
%   绘图函数在 plots/ne/，高程数据为 plots/geo/etopo_cn.nc。单张图出错时打印原因，其余图照常输出。
%   只重画正文图（不经过 main，不触发任何计算）：在工程根目录运行 setupPaths; paperFigures
%   无输入时自动读取定稿结果：优先用 results/main_progress_paper.mat 记录的批次，记录缺失时取
%   results/common/ 下最新一个含 results_all.mat 的批次，参数取该批次的 config.mat。
if nargin == 0
    [res, p, outDir] = loadFinal();
end
if nargin < 4
    nat = [];
end
here = fileparts(mfilename('fullpath'));
addpath(fullfile(here, 'ne'));
if ~exist(outDir, 'dir')
    mkdir(outDir);
end
old = get(groot, 'defaultAxesToolbarVisible');
set(groot, 'defaultAxesToolbarVisible', 'off');
cleanup = onCleanup(@() set(groot, 'defaultAxesToolbarVisible', old));

fprintf('  正文图：读取设计扫描、全国评估、标准地图与高程 ...\n');
Dt = nf_build(res, p, outDir, nat);
jobs = {
    'Fig2', '浩吉—长江走廊：地形晕渲、走廊放大与三维地形块', @nf_fig_corridor
    'Fig3', '可靠性规律：功率 × 质量热图、裕度山脊图、线路运量与分省循环铁', @nf_fig_law
    'Fig4', '干旱事件中的运行：铁裕度热图、走廊尖峰图与分省自持天数', @nf_fig_ops
    'Fig5', '国家尺度：最优路线、铁份额尖峰图与分省成本差', @nf_fig_national
    'Fig6', '稳健性：情景平行坐标、蒙特卡洛密度与成本最优概率地图', @nf_fig_econ
    };
files = {};
for k = 1:size(jobs, 1)
    t = tic;
    fprintf('  正文图 %d/%d  %s %s ...\n', k, size(jobs, 1), jobs{k, 1}, jobs{k, 2});
    try
        jobs{k, 3}(Dt);
        files{end + 1} = fullfile(outDir, [jobs{k, 1}, '.pdf']); %#ok<AGROW>
        fprintf('          %s 已生成（%.1f s）\n', jobs{k, 1}, toc(t));
    catch err
        where = '';
        if ~isempty(err.stack)
            where = sprintf('（%s 第 %d 行）', err.stack(1).name, err.stack(1).line);
        end
        fprintf(2, '          %s 生成失败：%s%s\n', jobs{k, 1}, err.message, where);
    end
end
end

function [res, p, outDir] = loadFinal()
% 读取定稿结果批次（区域实验结果与参数），输出目录为 results/paper/<时间戳>/figures
pp = params_paper();
root = pp.exp.resultsRoot;
stamp = '';  p = [];
fp = fullfile(root, 'main_progress_paper.mat');
if isfile(fp)
    L = load(fp, 'pr');
    if isfield(L.pr, 'stamp') && ~isempty(L.pr.stamp) && isfile(fullfile(root, 'common', L.pr.stamp, 'results_all.mat'))
        stamp = L.pr.stamp;  p = L.pr.p;
    end
end
if isempty(stamp)
    d = dir(fullfile(root, 'common', '*', 'results_all.mat'));
    if isempty(d)
        error('paperFigures:noResults', '在 %s 下找不到 results_all.mat。', fullfile(root, 'common'));
    end
    [~, k] = max([d.datenum]);
    [~, stamp] = fileparts(d(k).folder);
end
if isempty(p)
    L = load(fullfile(root, 'common', stamp, 'config.mat'), 'p');
    p = L.p;
end
fprintf('  正文图：结果批次 %s\n', stamp);
L = load(fullfile(root, 'common', stamp, 'results_all.mat'), 'results');
res = L.results;
outDir = fullfile(root, 'paper', stamp, 'figures');
end
