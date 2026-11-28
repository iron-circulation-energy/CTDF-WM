function files = saveChunked(ds, dirOut, prefix, chunkCols)
%SAVECHUNKED Save datasets as chunked .mat files: split state matrix S by columns (chunkCols columns per chunk),
%   saving other fields (transition indices, policy indices, metadata) in <prefix>_index.mat.
%   Read with loadChunked(dirOut, prefix).

if ~exist(dirOut, 'dir')
    mkdir(dirOut);
end
M = size(ds.S, 2);
nCh = max(1, ceil(M / chunkCols));
files = cell(1, nCh + 1);
for k = 1:nCh
    cols = (k - 1) * chunkCols + 1:min(M, k * chunkCols);
    Sk = ds.S(:, cols); %#ok<NASGU>
    files{k} = fullfile(dirOut, sprintf('%s_S_%03d.mat', prefix, k));
    save(files{k}, 'Sk', 'cols', '-v7.3');
end
meta = rmfield(ds, 'S'); %#ok<NASGU>
files{end} = fullfile(dirOut, sprintf('%s_index.mat', prefix));
% Write the index file last using atomic temporary-file + rename replacement: its presence indicates all chunks are complete (used for resume checks)
tmp = fullfile(dirOut, sprintf('%s_index.tmp.mat', prefix));
save(tmp, 'meta', 'M', 'nCh', '-v7.3');
movefile(tmp, files{end}, 'f');
end
