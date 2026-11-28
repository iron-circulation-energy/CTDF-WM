function s = lab(S, zh, en)
%LAB Choose English/Chinese figure text: return en when S.lang is 'en', otherwise zh.
if isfield(S, 'lang') && strcmpi(S.lang, 'en')
    s = en;
else
    s = zh;
end
end
