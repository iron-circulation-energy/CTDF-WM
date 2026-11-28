function style3d(ax, S)
%STYLE3D 3D axis styling: transparent background, light-gray grid/axis lines, gray tick labels, and dark axis labels.

set(ax, 'Box', 'off', 'Color', 'none', 'XGrid', 'on', 'YGrid', 'on', 'ZGrid', 'on', 'GridColor', S.grid, ...
    'GridAlpha', 1, 'XColor', S.axis, 'YColor', S.axis, 'ZColor', S.axis, 'FontName', S.font, ...
    'FontSize', S.fs - 0.5, 'LineWidth', 0.6, 'TickDir', 'out');
set(get(ax, 'XLabel'), 'Color', S.ink);
set(get(ax, 'YLabel'), 'Color', S.ink);
set(get(ax, 'ZLabel'), 'Color', S.ink);
end
