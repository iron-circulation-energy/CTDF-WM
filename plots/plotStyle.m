function S = plotStyle(p)
%PLOTSTYLE Unified style for paper simulation figures (based on templates: cyan—cream—ochre palette, proposed method emphasized in warm colors, comparators in cool colors/gray).
%   Supplementary figures are standalone; paperFigures combines them into a, b, c panels for main-text figures.
%   Visual rules
%     · Keep only left and bottom axes borders, outward ticks, light-gray grids; English figures use sans-serif Arial, Chinese figures serif Source Han Serif;
%     · Proposed method CTDF-WM consistently uses ochre (S.hero); comparators use dark blue, gold, cyan, light blue; fixed policies use medium gray;
%     · Highlight elements: red boxes (S.hl, key cells or regions), badges (key numbers), interval bands, and marginal distributions.
%   Output S fields
%     lang, font, fs, w; colors ink, axis, tick, grid, land, cream, accent, hero, hl, slate, teal, sand, dark, mute;
%     colormaps (256×3): div (dark cyan—cream—dark ochre, diverging), seq (cream—dark blue-green, sequential), warm (cream—dark ochre), year, flow (map flow lines);
%     methodColor(name), methodLabel(name), methodOrder; note (smoke-test notice).

S.lang = 'en';                         % All submission figures use English.
S.exportFs = 18;                      % Export font size (points), see scaleForExport
S.exportFont = 'Times New Roman';     % Export font, bold
if isfield(p, 'plot') && isfield(p.plot, 'exportFontSize') && ~isempty(p.plot.exportFontSize)
    S.exportFs = p.plot.exportFontSize;
end
if strcmp(S.lang, 'en')
    S.font = pickFont('Times New Roman', {'Times', 'Liberation Serif', 'DejaVu Serif'});
else
    S.font = pickFont(p.plot.font, {'Source Han Serif SC', 'Source Han Serif CN', '思源宋体', '思源宋体 CN', ...
        'Noto Serif CJK SC', 'Noto Serif SC', 'Songti SC', 'STSong', 'SimSun', '宋体', 'Times New Roman'});
end
S.fs = p.plot.fontSize;
S.w = p.plot.widthIn;

% Neutral colors
S.ink = hex2rgb('#262626');
S.axis = hex2rgb('#8C8C8C');
S.tick = hex2rgb('#6B6B6B');
S.grid = hex2rgb('#ECECEC');
S.land = hex2rgb('#EEF1F3');
S.cream = hex2rgb('#F6F2EA');
S.mute = hex2rgb('#9A9A9A');
% Theme colors (templates 8, 9: ochre, dark blue, cyan, gold)
S.hero = hex2rgb('#C8643C');          % Proposed method
S.accent = S.hero;
S.hl = hex2rgb('#C0392B');            % Red boxes and emphasis
S.slate = hex2rgb('#2C4E6E');
S.teal = hex2rgb('#3E9089');
S.sand = hex2rgb('#E0B062');
S.dark = hex2rgb('#1E3850');
S.sky = hex2rgb('#86AACB');

% Colormaps
S.div = makeMap({'#244B63', '#3E8089', '#8EC0B7', '#F4F0E8', '#EDBE9C', '#CF7A52', '#963B25'});
S.seq = makeMap({'#F5F3EC', '#D3E6DE', '#97C7BC', '#5AA29C', '#2F7684', '#1E4C66', '#16304A'});
S.warm = makeMap({'#F7F1E8', '#F0D3B8', '#E3A47E', '#CF7A52', '#A9502F', '#6E2E1C'});
S.year = makeMap({'#2C4A63', '#5F8F96', '#C9DDD3', '#EFE5C9', '#E2B87F', '#C66A45'});
S.flow = makeMap({'#3F5F8A', '#8FB1CA', '#F2E4C2', '#EE9C5E', '#CC4A31', '#8C1E1B'});
S.alpha = 0.2;

% Method colors: proposed method ochre, comparators cool colors, fixed policy gray (pairwise distinguishable, including for color-vision deficiencies).
keys = {'M1', 'M0', 'M2', 'M3', 'M4', 'M2o'};
cols = {'#C8643C', '#8C8C8C', '#2C4E6E', '#3E9089', '#86AACB', '#5B5B7A'};
labs = {'本文 CTDF-WM', '固定联合策略', '随机 MPC', '逐步世界模型', '无守恒流模型', '完全信息 MPC'};
if strcmp(S.lang, 'en')
    labs = {'CTDF-WM', 'Fixed policy', 'Stochastic MPC', 'Stepwise model', 'Unconstrained flow', 'MPC (perfect info.)'};
end
mc = containers.Map(keys, cellfun(@hex2rgb, cols, 'UniformOutput', false));
ml = containers.Map(keys, labs);
S.methodColor = @(name) lookupMap(mc, name, hex2rgb('#7A7A7A'));
S.methodLabel = @(name) lookupMap(ml, name, name);
S.methodOrder = {'M1', 'M2', 'M3', 'M4', 'M0'};
S.note = '';
if isfield(p, 'caseName') && strcmpi(p.caseName, 'smoke')
    S.note = lab(S, '冒烟算例', 'Smoke case');
end
end

function v = lookupMap(m, key, def)
if isKey(m, key)
    v = m(key);
else
    v = def;
end
end

function f = pickFont(pref, fallback)
% Try preferred and fallback fonts in order; return the first available system font (return the preferred font if listfonts is unavailable).
cand = [{pref}, fallback];
f = pref;
try
    av = lower(listfonts);
    for k = 1:numel(cand)
        if any(strcmp(av, lower(cand{k})))
            f = cand{k};
            return;
        end
    end
catch
    % No graphics environment: retain the preferred font.
end
end

function c = hex2rgb(h)
h = char(h);
c = [hex2dec(h(2:3)), hex2dec(h(4:5)), hex2dec(h(6:7))] / 255;
end

function M = makeMap(hexes)
% Evenly space color anchors and linearly interpolate a 256-level colormap.
A = cell2mat(cellfun(@hex2rgb, hexes(:), 'UniformOutput', false));
t = linspace(0, 1, size(A, 1));
M = interp1(t, A, linspace(0, 1, 256));
end
