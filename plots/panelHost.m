function [fig, P, isPanel] = panelHost(S, w, h, target)
%PANELHOST Plot host for a standalone figure or main-text panel.
%   If target is empty, create a w×h-inch figure (standalone, for supplementary material); if target is struct('fig', figure, 'pos', [x y w h]),
%   plot within the specified normalized region of a composite figure (main-text panel). P(q) maps normalized positions q in a standalone figure to that region,
%   for axes, colorbar, legend, and annotation Position; when isPanel is true, callers neither save the figure nor add notes.
if nargin < 4 || isempty(target)
    fig = styledFigure(S, w, h);
    P = @(q) q;
    isPanel = false;
else
    fig = target.fig;
    r = target.pos;
    P = @(q) [r(1) + q(1) * r(3), r(2) + q(2) * r(4), q(3) * r(3), q(4) * r(4)];
    isPanel = true;
end
end
