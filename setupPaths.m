function root = setupPaths()
%SETUPPATHS Add project subdirectories to the MATLAB path and check required toolboxes.
%   Required: Deep Learning Toolbox (dlarray, dlgradient, adamupdate), Optimization Toolbox (linprog).
%   Optional: Gurobi (recommended for inner dispatch and stochastic MPC), YALMIP, Parallel Computing Toolbox, MATPOWER (only with useDCPF).

root = fileparts(mfilename('fullpath'));
sub = {'config', 'topo', 'env', 'data', 'policies', 'ctdf', 'capacity', 'baselines', 'eval', 'plots', 'utils', 'tests', ...
    'national'};
for k = 1:numel(sub)
    addpath(fullfile(root, sub{k}));
end
v = ver;
names = {v.Name};
req = {'Deep Learning Toolbox', 'Optimization Toolbox'};
for k = 1:numel(req)
    if ~any(strcmp(names, req{k}))
        warning('setupPaths:toolbox', '%s was not detected; dependent features are unavailable.', req{k});
    end
end
if exist('gurobi', 'file') < 2
    fprintf('Note: Gurobi was not detected. LPs will use linprog (dual-simplex); stochastic MPC solves will be slower.\n');
end
end
