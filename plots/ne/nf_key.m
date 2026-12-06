function s = nf_key(s)
%NF_KEY 省级行政区名称的匹配关键字（去掉“省、市、自治区”等后缀），用于结果表与标准地图对齐
if iscell(s) || isstring(s)
    s = cellfun(@nf_key, cellstr(s), 'UniformOutput', false);
    return;
end
s = strtrim(char(s));
s = regexprep(s, '(维吾尔自治区|壮族自治区|回族自治区|特别行政区|自治区|省|市)$', '');
end
