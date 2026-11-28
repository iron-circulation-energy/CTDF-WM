function R = newRunDir(root, expName, stamp, p, extra)
%NEWRUNDIR Create results/<experiment>/<timestamp>/ and save reproducibility information (Sections 1 and 12).
%   Save config.mat (full parameters p, timestamp, extra information such as seeds and shared results directories used as dependencies),
%   ver.txt (MATLAB/toolbox versions, host information, GPU information), and open log.txt.
%   Output R: dir (directory), fid (log-file handle), stamp. Call fclose(R.fid) when finished.

if nargin < 5
    extra = struct();
end
R.dir = fullfile(root, expName, stamp);
if ~exist(R.dir, 'dir')
    mkdir(R.dir);
end
cfgInfo = extra; %#ok<NASGU>
save(fullfile(R.dir, 'config.mat'), 'p', 'stamp', 'cfgInfo');
txt = evalc('ver');
host = getenv('COMPUTERNAME');
if isempty(host)
    host = getenv('HOSTNAME');
end
gpuTxt = 'No available GPU';
try
    if canUseGPU()
        g = gpuDevice();
        gpuTxt = sprintf('GPU: %s (compute capability %s). GPU reductions and convolutions may be nondeterministic; results with the same seed may differ slightly.', ...
            g.Name, g.ComputeCapability);
    end
catch
end
fidv = fopen(fullfile(R.dir, 'ver.txt'), 'w');
fprintf(fidv, '%s\nHost: %s\nComputer architecture: %s\nLogical cores: %d\n%s\n', txt, host, computer('arch'), ...
    feature('numcores'), gpuTxt);
fclose(fidv);
R.fid = fopen(fullfile(R.dir, 'log.txt'), 'a');
R.stamp = stamp;
logMsg(R.fid, 'Results directory: %s', R.dir);
end
