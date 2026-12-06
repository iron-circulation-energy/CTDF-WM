function ap_savefig(C, f, name)
%AP_SAVEFIG 导出矢量 PDF、600 dpi PNG 与可编辑 FIG
p = fullfile(C.figDir, name);
ct = 'vector';
ax = findall(f, 'Type', 'axes');                                 % 关闭坐标区工具栏，避免导出时出现工具栏
for k = 1:numel(ax); try; ax(k).Toolbar.Visible = 'off'; catch; end; end
drawnow;
if ischar(f.UserData) && strcmp(f.UserData, 'raster'); ct = 'image'; end     % 含地形曲面与半透明填充的图按 600 dpi 图像导出
try
    if strcmp(ct, 'image')
        exportgraphics(f, [p '.pdf'], 'ContentType', 'image', 'Resolution', 600, 'BackgroundColor', 'white');
    else
        exportgraphics(f, [p '.pdf'], 'ContentType', 'vector', 'BackgroundColor', 'white');
    end
catch
    if strcmp(ct, 'image'); print(f, [p '.pdf'], '-dpdf', '-opengl', '-r600'); else; print(f, [p '.pdf'], '-dpdf', '-painters'); end
end
try
    exportgraphics(f, [p '.png'], 'Resolution', 600, 'BackgroundColor', 'white');
catch
    print(f, [p '.png'], '-dpng', '-r600');
end
savefig(f, [p '.fig']);
close(f);
end
