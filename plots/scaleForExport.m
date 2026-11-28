function scaleForExport(fig)
%SCALEFOREXPORT Standardize export fonts: bold Times New Roman, scaling the base size to the target (default 18 pt).
%   styledFigure lays out plots at drawing sizes (7 pt main text, 9 pt supplement); at export, figure dimensions, all font sizes, line widths, and markers
%   scale uniformly by k = target font size / drawing font size, preserving layout proportions while enlarging the whole figure.
%   styledFigure stores drawing size and target settings in figure appdata (CTDF_export).
E = [];
try
    E = getappdata(fig, 'CTDF_export');
catch
end
if isempty(E) || ~isfield(E, 'baseFs') || ~(E.baseFs > 0)
    return;
end
if isappdata(fig, 'CTDF_scaled')
    return;                                               % Already scaled; do not repeat
end
k = E.fs / E.baseFs;
% 1 Fix axis ticks first: MATLAB will not reselect ticks when output size changes, preserving one-to-one tick/label correspondence
for ax = findall(fig, 'Type', 'axes')'
    for d = {'X', 'Y', 'Z'}
        try
            set(ax, [d{1}, 'Tick'], get(ax, [d{1}, 'Tick']));
        catch
        end
    end
end
for cb = findall(fig, 'Type', 'colorbar')'
    try
        set(cb, 'Ticks', get(cb, 'Ticks'));
    catch
    end
end
% Scale output paper uniformly by k; keep the onscreen figure size unchanged (oversized windows are clipped to screen dimensions, altering aspect ratio); export layout follows paper size
u = get(fig, 'Units');
set(fig, 'Units', 'inches');
pos = get(fig, 'Position');
set(fig, 'Units', u);
w = pos(3) * k;
h = pos(4) * k;
set(fig, 'PaperUnits', 'inches', 'PaperPositionMode', 'manual', 'PaperSize', [w, h], 'PaperPosition', [0, 0, w, h]);
% 2 Font sizes, typeface, and bold weight: process text first (including axis labels and titles), then axes, legends, and colorbars to avoid double scaling
txt = findall(fig, 'Type', 'text');
fsT = {};
if ~isempty(txt), fsT = get(txt, {'FontSize'}); end
oth = findall(fig, '-property', 'FontSize');
if ~isempty(oth)
    ty = get(oth, {'Type'});
    oth = oth(~strcmp(ty, 'text'));
end
fsO = {};
if ~isempty(oth), fsO = get(oth, {'FontSize'}); end
for i = 1:numel(txt)
    try
        set(txt(i), 'FontSize', fsT{i} * k, 'FontName', E.font, 'FontWeight', E.weight);
    catch
    end
end
for i = 1:numel(oth)
    try
        set(oth(i), 'FontSize', fsO{i} * k, 'FontName', E.font, 'FontWeight', E.weight);
    catch
    end
end
% 2b Text: replace remaining Chinese with English and full-width punctuation with half-width punctuation
for h = findall(fig, '-property', 'String')'
    try
        if ~isa(h, 'matlab.ui.control.UIControl')
            set(h, 'String', enText(get(h, 'String')));
        end
    catch
    end
end
hasCJK = @(v) any(cellfun(@(q) any(double(q) > 127 & ~ismember(double(q), double('−–—×≤≥°·±µκγεΔ'))), cellstr(v)));
for h = findall(fig, 'Type', 'axes')'
    for ax = {'XTickLabel', 'YTickLabel', 'ZTickLabel'}
        try
            v = get(h, ax{1});
            if ~isempty(v) && hasCJK(v)
                set(h, ax{1}, enText(v));
            end
        catch
        end
    end
end
for h = findall(fig, 'Type', 'colorbar')'
    try
        v = get(h, 'TickLabels');
        if ~isempty(v) && hasCJK(v)
            set(h, 'TickLabels', enText(v));
        end
    catch
    end
end
left = {};
for h = findall(fig, '-property', 'String')'
    try
        v = get(h, 'String');
        v = cellstr(v);
        v = v(cellfun(@(q) any(q >= 19968 & q <= 40959), v));
        left = [left, v(:)']; %#ok<AGROW>
    catch
    end
end
if ~isempty(left)
    fprintf('  [English-label check] %s still contains Chinese text: %s\n', get(fig, 'Name'), strjoin(unique(left), ' | '));
end
% 3 Line widths, marker sizes, and scatter areas
L = findall(fig, '-property', 'LineWidth');
for i = 1:numel(L)
    try
        set(L(i), 'LineWidth', get(L(i), 'LineWidth') * k);
    catch
    end
end
M = findall(fig, '-property', 'MarkerSize');
for i = 1:numel(M)
    try
        set(M(i), 'MarkerSize', get(M(i), 'MarkerSize') * k);
    catch
    end
end
Sc = findall(fig, 'Type', 'scatter');
for i = 1:numel(Sc)
    try
        set(Sc(i), 'SizeData', get(Sc(i), 'SizeData') * k ^ 2);
    catch
    end
end
setappdata(fig, 'CTDF_scaled', true);
drawnow;
end
