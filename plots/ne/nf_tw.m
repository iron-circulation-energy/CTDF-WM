function nf_tw(part, err)
%NF_TW 面板绘制失败时打印原因，其余面板照常输出
w = '';
if ~isempty(err.stack); w = sprintf('（%s 第 %d 行）', err.stack(1).name, err.stack(1).line); end
fprintf(2, '          面板 %s 绘制失败：%s%s\n', part, err.message, w);
end
