function nf_letter(f, p, s)
%NF_LETTER 子图编号（小写粗体），p 为归一化左上角位置
st = ap_style();
annotation(f, 'textbox', [p(1) p(2) - 0.025 0.03 0.03], 'String', s, 'FontName', st.font, 'FontWeight', 'bold', ...
    'FontSize', 16, 'EdgeColor', 'none', 'Margin', 0, 'VerticalAlignment', 'bottom');
end
