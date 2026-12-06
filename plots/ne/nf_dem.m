function [la, lo, z] = nf_dem(f)
%NF_DEM 读取 NetCDF 高程（自动识别纬度、经度、高程变量名与维度顺序）
info = ncinfo(f);  vn = {info.Variables.Name};
nLa = vn{find(ismember(lower(vn), {'latitude','lat','y'}), 1)};
nLo = vn{find(ismember(lower(vn), {'longitude','lon','x'}), 1)};
nZ  = vn{find(ismember(lower(vn), {'z','elevation','altitude','band1'}), 1)};
la = double(ncread(f, nLa));  lo = double(ncread(f, nLo));  z = double(squeeze(ncread(f, nZ)));
la = la(:);  lo = lo(:);
if size(z,1) == numel(lo) && size(z,2) == numel(la); z = z.'; end
lo(lo > 180) = lo(lo > 180) - 360;
z(~isfinite(z) | z < -20000) = 0;
end
