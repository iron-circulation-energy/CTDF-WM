function fig = styledFigure(S, w, h)
%STYLEDFIGURE Create an invisible figure using plotStyle specifications (width w, height h, inches), setting default fonts, sizes, linewidths, and axes style.

fig = figure('Visible', 'off', 'Units', 'inches', 'Position', [1, 1, w, h], 'Color', 'w', 'InvertHardcopy', 'off', ...
    'PaperUnits', 'inches', 'PaperSize', [w, h], 'PaperPosition', [0, 0, w, h]);
set(fig, 'DefaultAxesFontName', S.font, 'DefaultAxesFontSize', S.fs, 'DefaultTextFontName', S.font, ...
    'DefaultTextFontSize', S.fs, 'DefaultTextColor', S.ink, 'DefaultLineLineWidth', 1.0, ...
    'DefaultAxesLineWidth', 0.6, 'DefaultAxesBox', 'off', 'DefaultAxesTickDir', 'out', ...
    'DefaultAxesTickLength', [0.012, 0.012], 'DefaultAxesXColor', S.axis, 'DefaultAxesYColor', S.axis, ...
    'DefaultAxesZColor', S.axis, 'DefaultAxesGridColor', S.grid, 'DefaultAxesGridAlpha', 1, ...
    'DefaultAxesGridLineStyle', '-');
E = struct('baseFs', S.fs, 'fs', 18, 'font', 'Times New Roman', 'weight', 'bold');
if isfield(S, 'exportFs') && ~isempty(S.exportFs), E.fs = S.exportFs; end
if isfield(S, 'exportFont') && ~isempty(S.exportFont), E.font = S.exportFont; end
setappdata(fig, 'CTDF_export', E);
try
    set(fig, 'DefaultLegendFontName', S.font, 'DefaultLegendFontSize', S.fs - 0.5, 'DefaultLegendBox', 'off');
catch
    % Some environments do not support default legend properties
end
end
