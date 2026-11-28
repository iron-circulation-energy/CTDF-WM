function saveFigure(fig, outBase)
%SAVEFIGURE Save figures as .fig, .pdf (vector), and .png (600 dpi).
%   Generate figures invisibly during execution and close after saving (avoid accumulating windows or stealing focus during long runs); reopening .fig makes them visible,
%   and showFigures can open all result figures at once. After setappdata(groot, 'CTDF_keepFigures', true), saved figures remain open and visible.

[d, ~] = fileparts(outBase);
if ~isempty(d) && ~exist(d, 'dir')
    mkdir(d);
end
scaleForExport(fig);                                        % Bold Times New Roman at the target size (default 18 points)
set(fig, 'CreateFcn', 'set(gcbo, ''Visible'', ''on'')');   % Generate invisibly; visible when reopening .fig.
savefig(fig, [outBase, '.fig']);
if isappdata(fig, 'CTDF_scaled')
    % Export at paper size (see scaleForExport): vector PDF and 300 dpi PNG (enlarged paper gives approximately 700 dpi or higher at final figure size).
    try
        print(fig, [outBase, '.pdf'], '-dpdf', '-vector');
    catch
        print(fig, [outBase, '.pdf'], '-dpdf', '-painters');
    end
    print(fig, [outBase, '.png'], '-dpng', '-r300');
else
    exportgraphics(fig, [outBase, '.pdf'], 'ContentType', 'vector');
    exportgraphics(fig, [outBase, '.png'], 'Resolution', 600);
end
keep = false;
try
    k = getappdata(groot, 'CTDF_keepFigures');
    keep = ~isempty(k) && logical(k(1));
catch
end
if keep
    [~, nm] = fileparts(outBase);
    set(fig, 'Visible', 'on', 'Name', nm, 'NumberTitle', 'off');
    drawnow;
else
    close(fig);
end
end
