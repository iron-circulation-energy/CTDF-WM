function s = mline(c)
%MLINE Join multiple text lines (cellstr) into a character vector with newlines, so text-object String is always character data,
%   allowing uniform reads by tests and export scripts (string(get(t, 'String'))). Return character input unchanged.
if iscell(c)
    s = strjoin(c(:)', char(10));
else
    s = c;
end
end
