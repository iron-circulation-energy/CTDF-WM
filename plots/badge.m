function h = badge(ax, x, y, txt, S, col, varargin)
%BADGE Key-number badge: text box with a pale background and thin colored border (template mean/rank annotations and in-figure conclusions).
%   h = badge(ax, x, y, txt, S, col, name-value...), where col is text/border color; pass remaining arguments to text (e.g., 'Units','normalized').
if nargin < 6 || isempty(col)
    col = S.hero;
end
h = text(ax, x, y, txt, 'Color', col, 'FontName', S.font, 'FontSize', S.fs - 0.5, 'FontWeight', 'bold', ...
    'BackgroundColor', 0.10 * col + 0.90 * [1, 1, 1], 'EdgeColor', 0.55 * col + 0.45 * [1, 1, 1], ...
    'LineWidth', 0.6, 'Margin', 1.5, 'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', varargin{:});
end
