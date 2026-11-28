function [len, startIdx] = runLengths(mask)
%RUNLENGTHS Lengths and starting positions of consecutive true runs in a logical sequence (for low-wind/solar and surplus-event durations).

mask = logical(mask(:))';
d = diff([false, mask, false]);
startIdx = find(d == 1);
stopIdx = find(d == -1) - 1;
len = stopIdx - startIdx + 1;
end
