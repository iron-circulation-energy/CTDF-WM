function results = reproduceRun(configFile, only)
%REPRODUCERUN Reproduce a run from saved config.mat with one command: read full parameters p and rerun specified experiments.
%   results = reproduceRun('results/E3/20261009_120000/config.mat', {'E3'})
%   All random numbers derive from p.seed and experiment seeds; CPU results are bitwise reproducible; GPU results may have small nondeterministic differences (see ver.txt).

setupPaths();
L = load(configFile, 'p');
if nargin < 2 || isempty(only)
    results = runExperiments(L.p);
else
    results = runExperiments(L.p, struct('only', {only}));
end
end
