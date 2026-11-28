function v = tcol(T, name, default)
%TCOL Read a column from a result table (table or struct of column vectors); return default if absent (empty by default).
%   Convert string columns to cellstr for strcmp comparisons.
if nargin < 3
    default = [];
end
has = false;
if isstruct(T)
    has = isfield(T, name);
else
    try
        has = any(strcmp(T.Properties.VariableNames, name));
    catch
        has = false;
    end
end
if ~has
    v = default;
    return;
end
v = T.(name);
if ~isnumeric(v) && ~islogical(v)
    v = cellstr(v);
end
end
