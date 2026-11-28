function ok = refreshFigure(base, baseFs)
%REFRESHFIGURE Open saved base.fig and re-export .pdf/.png/.fig using the unified specification (bold Times New Roman, 18 points, all English).
%   For supplementary figures: retain data and layout, updating only fonts, sizes, and remaining Chinese text; no recomputation required.
%   Skip figures already exported to the new specification (appdata CTDF_scaled). baseFs is the original drawing font size (default 9 points).
if nargin < 2 || isempty(baseFs)
    baseFs = 9;
end
ok = false;
f = [base, '.fig'];
if ~isfile(f)
    return;
end
fig = openfig(f, 'invisible');
if isappdata(fig, 'CTDF_scaled')
    close(fig);
    ok = true;
    return;
end
if ~isappdata(fig, 'CTDF_export')
    setappdata(fig, 'CTDF_export', struct('baseFs', baseFs, 'fs', 18, 'font', 'Times New Roman', 'weight', 'bold'));
end
set(fig, 'Visible', 'off');
[~, nm] = fileparts(base);
set(fig, 'Name', nm);
saveFigure(fig, base);
ok = true;
end
