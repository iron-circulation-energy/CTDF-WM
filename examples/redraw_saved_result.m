function files = redraw_saved_result(artifactDir, outputDir)
%REDRAW_SAVED_RESULT Redraw the Fig. 2c curve from the saved E2 experiment.
%   FILES contains the absolute paths to the PNG, PDF, and FIG outputs.
%   Optional ARTIFACTDIR and OUTPUTDIR override the repository-relative
%   defaults artifacts/paper and results/examples. Relative overrides
%   resolve against the current MATLAB folder.

arguments
    artifactDir (1,1) string = ""
    outputDir (1,1) string = ""
end

repoRoot = fileparts(fileparts(mfilename('fullpath')));
if strlength(artifactDir) == 0
    artifactDir = fullfile(repoRoot, 'artifacts', 'paper');
end
if strlength(outputDir) == 0
    outputDir = fullfile(repoRoot, 'results', 'examples');
end

artifactFile = fullfile(artifactDir, 'e2_results.mat');
if ~isfile(artifactFile)
    error('redraw_saved_result:MissingArtifact', 'E2 artifact was not found at %s.', artifactFile);
end
if isempty(whos('-file', artifactFile, 'e2'))
    error('redraw_saved_result:InvalidResult', '%s must contain the variable e2.', artifactFile);
end
saved = load(artifactFile, 'e2');
e2 = saved.e2;
if ~isstruct(e2) || ~isscalar(e2) || ~all(isfield(e2, {'summary', 'capacity'}))
    error('redraw_saved_result:InvalidResult', 'e2 in %s must be a scalar struct with summary and capacity fields.', artifactFile);
end

requiredColumns = {'method', 'c', 'eventF_mean'};
if istable(e2.summary)
    summaryFields = e2.summary.Properties.VariableNames;
elseif isstruct(e2.summary) && isscalar(e2.summary)
    summaryFields = fieldnames(e2.summary);
else
    error('redraw_saved_result:InvalidSummary', 'e2.summary must be a table or a scalar struct of columns.');
end
missing = setdiff(requiredColumns, summaryFields, 'stable');
if ~isempty(missing)
    error('redraw_saved_result:InvalidSummary', 'e2.summary is missing columns: %s.', strjoin(missing, ', '));
end
if any(cellfun(@(name) isempty(e2.summary.(name)), requiredColumns))
    error('redraw_saved_result:InvalidSummary', 'e2.summary must have nonempty method, c, and eventF_mean columns.');
end

requiredCapacity = {'M_crit', 'M_eps', 'M_LL'};
if ~isstruct(e2.capacity) || ~isscalar(e2.capacity)
    error('redraw_saved_result:InvalidCapacity', 'e2.capacity must be a scalar struct.');
end
missing = requiredCapacity(~isfield(e2.capacity, requiredCapacity));
if ~isempty(missing)
    error('redraw_saved_result:InvalidCapacity', 'e2.capacity is missing fields: %s.', strjoin(missing, ', '));
end
if ~all(cellfun(@(name) isnumeric(e2.capacity.(name)) && ...
        isreal(e2.capacity.(name)) && isscalar(e2.capacity.(name)), requiredCapacity)) || ...
        ~isfinite(e2.capacity.M_crit) || e2.capacity.M_crit <= 0
    error('redraw_saved_result:InvalidCapacity', 'Capacity references must be real numeric scalars, with finite positive M_crit.');
end

if ~isfolder(outputDir)
    [created, message] = mkdir(outputDir);
    if ~created
        error('redraw_saved_result:OutputDirectory', 'Could not create %s. %s', outputDir, message);
    end
end
[found, outputDetails] = fileattrib(outputDir);
if ~found
    error('redraw_saved_result:OutputDirectory', 'Could not resolve %s. %s', outputDir, outputDetails);
end
outBase = fullfile(outputDetails.Name, 'mass_risk_curve');

originalPath = path;
restorePath = onCleanup(@() path(originalPath));
addpath(fullfile(repoRoot, 'config'), fullfile(repoRoot, 'plots'));
F21_reliabilityCurve(e2, plotStyle(params_paper()), outBase);

files = struct('png', [outBase, '.png'], 'pdf', [outBase, '.pdf'], 'fig', [outBase, '.fig']);
end
