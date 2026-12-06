function rgb = nf_shade(z, cm, zmax, ve, cSea)
%NF_SHADE 地形晕渲：高程上色 × 光照（方位 315°、高度 45°），海面统一着色
zz = min(max(z, 0), zmax);
[gx, gy] = gradient(zz*ve);
az = deg2rad(315);  el = deg2rad(45);
nrm = sqrt(gx.^2 + gy.^2 + 1);
I = (-gx*cos(el)*sin(az) - gy*cos(el)*cos(az) + sin(el))./nrm;
I = min(max((I - min(I(:)))/max(max(I(:)) - min(I(:)), eps), 0), 1);
idx = 1 + round(zz/zmax*(size(cm,1) - 1));
rgb = zeros([size(z) 3]);
for c = 1:3
    base = reshape(cm(idx, c), size(z));
    rgb(:,:,c) = base.*(0.62 + 0.45*I);
end
rgb = min(rgb, 1);
sea = z < 0;
for c = 1:3; t = rgb(:,:,c); t(sea) = cSea(c); rgb(:,:,c) = t; end
end
