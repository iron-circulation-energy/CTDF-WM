function figs = showFigures(what, stamp)
%SHOWFIGURES Open saved result figures (.fig) and keep them visible, docked as tabs in one window.
%   showFigures()            Main-text figures (results/paper/<timestamp>/figures); if none exist, open figures from experiment directories.
%   showFigures('all')       All experiment directories (E1—E7, common), main-text figures, and national-assessment figures
%   showFigures('E2')        A specific experiment directory (E1—E7, common)
%   showFigures('national')  National-assessment figures (N01—N09)
%   showFigures(folder)      Any folder (recursively search for .fig)
%   stamp defaults to the latest run timestamp in main_progress_paper.mat.
%   Close all: close all.
setupPaths();
if nargin < 1 || isempty(what)
    what = 'paper';
end
p = params_paper();
root = p.exp.resultsRoot;
if nargin < 2 || isempty(stamp)
    stamp = '';
    f = fullfile(root, 'main_progress_paper.mat');
    if isfile(f)
        L = load(f, 'pr');
        stamp = L.pr.stamp;
    end
end
n = params_national();
dirs = {};
if isfolder(what)
    dirs = {what};
else
    switch lower(what)
        case 'paper'
            dirs = {fullfile(root, 'paper', stamp, 'figures')};
            if ~isfolder(dirs{1})
                dirs = expDirs(root, stamp);
            end
        case 'all'
            dirs = [expDirs(root, stamp), {fullfile(root, 'paper', stamp, 'figures'), n.figDir}];
        case 'national'
            dirs = {n.figDir};
        otherwise
            dirs = {fullfile(root, upper(what), stamp)};
            if strcmpi(what, 'common')
                dirs = {fullfile(root, 'common', stamp)};
            end
    end
end
files = {};
for k = 1:numel(dirs)
    if isfolder(dirs{k})
        L = dir(fullfile(dirs{k}, '**', '*.fig'));
        files = [files, fullfile({L.folder}, {L.name})]; %#ok<AGROW>
    end
end
files = unique(files, 'stable');
if isempty(files)
    fprintf('No .fig files found: %s\n', strjoin(dirs, '；'));
    figs = gobjects(0);
    return;
end
old = get(groot, 'DefaultFigureWindowStyle');
set(groot, 'DefaultFigureWindowStyle', 'docked');
figs = gobjects(numel(files), 1);
for k = 1:numel(files)
    try
        figs(k) = openfig(files{k}, 'new', 'visible');
        [~, nm] = fileparts(files{k});
        set(figs(k), 'Name', nm, 'NumberTitle', 'off', 'WindowStyle', 'docked');   % Window styles saved in .fig override defaults.
    catch err
        warning('showFigures:open', 'Could not open %s: %s', files{k}, err.message);
    end
end
set(groot, 'DefaultFigureWindowStyle', old);
drawnow;
fprintf('Opened %d figures (docked as tabs in one window; use close all to close them).\n', nnz(isgraphics(figs)));
end

function d = expDirs(root, stamp)
d = {};
for e = {'common', 'E1', 'E2', 'E3', 'E4', 'E5', 'E6', 'E7'}
    q = fullfile(root, e{1}, stamp);
    if isfolder(q)
        d{end + 1} = q; %#ok<AGROW>
    end
end
end
