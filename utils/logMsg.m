function logMsg(fid, fmt, varargin)
%LOGMSG Write timestamped messages to both command line and log file (command line only when fid is empty or < 0).

msg = sprintf(fmt, varargin{:});
line = sprintf('[%s] %s\n', char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss')), msg);
fprintf('%s', line);
if ~isempty(fid) && fid > 0
    fprintf(fid, '%s', line);
end
end
