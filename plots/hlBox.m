function h = hlBox(ax, x0, y0, w, hgt, S, lw)
%HLBOX Red-box highlight (template 7: maximum cell in the month × hour heatmap): draw a red rectangular outline at data coordinates (x0, y0, w, hgt).
if nargin < 7 || isempty(lw)
    lw = 1.4;
end
h = plot(ax, x0 + [0, w, w, 0, 0], y0 + [0, 0, hgt, hgt, 0], '-', 'Color', S.hl, 'LineWidth', lw, 'Clipping', 'off');
end
