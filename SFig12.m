function SFig12()
%SFIG12 Redraw supplementary Figure 12 (provincial event-buffer mass versus multi-year inventory, N05) using existing national assessment results without recomputation.
%   Also overwrite figures\national\N05_capacity_check and results\paper\<timestamp>\figures\SFig12_N05_capacity_check.
root = setupPaths();
L = load(fullfile(root, 'results', 'main_progress_paper.mat'), 'pr');
pr = L.pr;
n = params_national();
R = load(fullfile(n.outDir, 'national_results.mat'), 'R');
S = plotStyle(pr.p);
N05_capacityCheck(R.R, S, fullfile(n.figDir, 'N05_capacity_check'));
paper = fullfile(pr.p.exp.resultsRoot, 'paper', pr.stamp, 'figures');
ext = {'.pdf', '.png', '.fig'};
for e = 1:numel(ext)
    src = fullfile(n.figDir, ['N05_capacity_check', ext{e}]);
    if isfile(src) && isfolder(paper)
        copyfile(src, fullfile(paper, ['SFig12_N05_capacity_check', ext{e}]));
    end
end
fprintf('Generated Supplementary Fig. 12: %s\n', fullfile(paper, 'SFig12_N05_capacity_check.png'));
end
