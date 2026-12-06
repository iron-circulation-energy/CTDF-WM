function ap_hexbin(ax, x, y, xr, yr, nx, cmap)
%AP_HEXBIN 六边形分箱密度（对数色标），不依赖统计工具箱
%  在归一化坐标中划分尖顶六边形网格（宽为1），再换回数据坐标绘制
ok = isfinite(x) & isfinite(y) & x >= xr(1) & x <= xr(2) & y >= yr(1) & y <= yr(2);
x = x(ok);  y = y(ok);
if isempty(x); return; end
kx = (xr(2) - xr(1))/nx;  ky = (yr(2) - yr(1))/nx;
u = (x - xr(1))/kx;  w = (y - yr(1))/ky;
r3 = sqrt(3);
iA = round(u);        jA = round(w/r3);        dA = (u - iA).^2 + (w - jA*r3).^2;
iB = round(u - 0.5);  jB = round(w/r3 - 0.5);  dB = (u - iB - 0.5).^2 + (w - (jB + 0.5)*r3).^2;
useA = dA <= dB;
cu = iA.*useA + (iB + 0.5).*~useA;
cw = (jA*r3).*useA + ((jB + 0.5)*r3).*~useA;
[key, ~, id] = unique(round([cu cw]*1e6)/1e6, 'rows');
cnt = accumarray(id, 1);
lc = log10(cnt);  m = max(lc);  if m <= 0; m = 1; end
a = (0:5)'*pi/3 + pi/6;  rr = 1/r3;
for k = 1:size(key,1)
    c = cmap(1 + round(255*lc(k)/m), :);
    px = xr(1) + (key(k,1) + rr*cos(a))*kx;
    py = yr(1) + (key(k,2) + rr*sin(a))*ky;
    patch(ax, px, py, c, 'EdgeColor', 'w', 'LineWidth', 0.3);
end
colormap(ax, cmap);  caxis(ax, [0 m]);
end
