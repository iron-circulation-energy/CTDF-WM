function m = nf_seq()
%NF_SEQ 青绿序列色（与补充图 N01、N02 相同：米白—浅青—青绿—深青—墨蓝）
h = {'#F5F3EC', '#D3E6DE', '#97C7BC', '#5AA29C', '#2F7684', '#1E4C66', '#16304A'};
a = zeros(numel(h), 3);
for i = 1:numel(h); a(i,:) = sscanf(h{i}(2:end), '%2x%2x%2x')'/255; end
x = linspace(0, 1, numel(h));  xi = linspace(0, 1, 256);
m = [interp1(x, a(:,1), xi, 'pchip')', interp1(x, a(:,2), xi, 'pchip')', interp1(x, a(:,3), xi, 'pchip')'];
m = min(max(m, 0), 1);
end
