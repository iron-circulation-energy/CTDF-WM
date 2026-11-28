function ia = addNanhaiInset(fig, S, pos, names, cols)
%ADDNANHAIINSET South China Sea islands inset at the lower right of national maps (same choropleth colors and South China Sea dashed line as the main map); pos is a normalized position.
ia = axes(fig, 'Position', pos);
drawProvMap(ia, S, [106.5, 123.0, 3.0, 23.5], names, cols, struct('edge', 0.3));
set(ia, 'XColor', [0.55, 0.55, 0.55], 'YColor', [0.55, 0.55, 0.55], 'LineWidth', 0.7);
text(ia, 122.6, 3.6, lab(S, '南海诸岛', 'South China Sea Islands'), 'HorizontalAlignment', 'right', 'VerticalAlignment', 'bottom', ...
    'FontSize', S.fs - 2, 'Color', [0.35, 0.35, 0.35]);
end
