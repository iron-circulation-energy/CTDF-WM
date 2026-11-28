function ac = drawColorbar(fig, pos, cmap, lims, ticks, tickLabels, label, S, orient)
%DRAWCOLORBAR Thin colorbar (template style): draw a color band on separate axes at pos (normalized figure coordinates), without a border and with outward ticks.
%   cmap is a K×3 colormap; lims = [lo hi] gives values at the color-band ends; ticks contains tick values (five automatically if empty), tickLabels contains tick text
%   (default %g if empty); label is the colorbar title; orient is 'v' (default, ticks on right, vertical title on right), 'vt' (ticks on right, title above),
%   or 'h' (ticks below, title above).
%   Unlike MATLAB colorbar, this function is independent of the axes colormap, allowing multiple colorbars with different colormaps in one figure.

if nargin < 9 || isempty(orient)
    orient = 'v';
end
if isempty(ticks)
    ticks = linspace(lims(1), lims(2), 5);
end
if isempty(tickLabels)
    tickLabels = arrayfun(@(v) sprintf('%g', v), ticks, 'UniformOutput', false);
end
K = size(cmap, 1);
img = reshape(cmap, [K, 1, 3]);
v = linspace(lims(1), lims(2), K);
ac = axes(fig, 'Position', pos);
if strcmpi(orient, 'h')
    image(ac, v, [0, 1], permute(img, [2, 1, 3]));
    set(ac, 'YDir', 'normal', 'YTick', [], 'XTick', ticks, 'XTickLabel', tickLabels, 'XAxisLocation', 'bottom');
    xlim(ac, lims);
    ylim(ac, [0, 1]);
    if ~isempty(label)
        text(ac, lims(1), 1.25, label, 'HorizontalAlignment', 'left', 'VerticalAlignment', 'bottom', ...
            'FontSize', S.fs - 1, 'Color', S.ink, 'FontName', S.font, 'Clipping', 'off');
    end
else
    image(ac, [0, 1], v, img);
    set(ac, 'YDir', 'normal', 'XTick', [], 'YTick', ticks, 'YTickLabel', tickLabels, 'YAxisLocation', 'right');
    ylim(ac, lims);
    xlim(ac, [0, 1]);
    if strcmpi(orient, 'vt')
        text(ac, 0, lims(2) + 0.04 * diff(lims), label, 'HorizontalAlignment', 'left', 'VerticalAlignment', 'bottom', ...
            'FontSize', S.fs - 1, 'Color', S.ink, 'FontName', S.font, 'Clipping', 'off');
    else
        yl = ylabel(ac, label);
        set(yl, 'FontSize', S.fs - 0.5, 'Color', S.ink, 'FontName', S.font);
    end
end
set(ac, 'Box', 'off', 'TickDir', 'out', 'TickLength', [0.02, 0.02], 'XColor', S.tick, 'YColor', S.tick, ...
    'FontName', S.font, 'FontSize', S.fs - 1, 'LineWidth', 0.5, 'Layer', 'top');
end
