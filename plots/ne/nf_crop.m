function [la, lo, z] = nf_crop(D, w, k)
%NF_CROP 按经纬度窗口 w = [经度1 经度2 纬度1 纬度2] 重采样高程，网格间距为原分辨率的 k 倍
LA = D.la(:);  LO = D.lo(:);  Z = D.z;
if size(Z,1) ~= numel(LA) && size(Z,2) == numel(LA); Z = Z.'; end
if LA(end) < LA(1); LA = flipud(LA);  Z = flipud(Z); end
if LO(end) < LO(1); LO = flipud(LO);  Z = fliplr(Z); end
d  = abs(LA(2) - LA(1))*k;
la = (w(3):d:w(4))';  lo = (w(1):d:w(2))';
F  = griddedInterpolant({LA, LO}, Z, 'linear', 'nearest');
z  = F({la, lo});
z(~isfinite(z)) = 0;
end
