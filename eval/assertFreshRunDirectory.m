function assertFreshRunDirectory(resultsRoot, stamp)
%ASSERTFRESHRUNDIRECTORY Do not overwrite an existing run directory when starting a new run.
d=fullfile(resultsRoot,'common',stamp);
if isfolder(d) || isfile(d)
    error('runExperiments:existingRun', ...
        'Run %s already exists. Use resume=true for the same inputs, or a new stamp for a new run.',stamp);
end
end
