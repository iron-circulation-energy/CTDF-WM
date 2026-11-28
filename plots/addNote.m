function addNote(fig, S, txt)
%ADDNOTE Add explanatory text at the lower right of the figure (e.g., data type or approximate locations); also include S.note (smoke-test notice) if nonempty.
%   Interpret text as TeX (allowing subscripts such as P_F, W_1); do not include unescaped \ or ^ in notes.

parts = {};
if nargin >= 3 && ~isempty(txt)
    parts{end + 1} = txt;
end
if ~isempty(S.note)
    parts{end + 1} = S.note;
end
if isempty(parts)
    return;
end
annotation(fig, 'textbox', [0.30, 0.0, 0.695, 0.035], 'String', strjoin(parts, lab(S, '；', '; ')), 'EdgeColor', 'none', ...
    'HorizontalAlignment', 'right', 'VerticalAlignment', 'bottom', 'Color', [0.69, 0.23, 0.18], ...
    'FontName', S.font, 'FontSize', S.fs - 1.5, 'Interpreter', 'tex', 'FitBoxToText', 'off');
end
