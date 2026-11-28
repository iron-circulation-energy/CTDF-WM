function finishFigure(fig, S, outBase, isPanel, note)
%FINISHFIGURE Annotate and save a standalone figure; main-text panels are saved centrally by paperFigures.
if isPanel
    return;
end
if nargin >= 5 && ~isempty(note)
    addNote(fig, S, note);
else
    addNote(fig, S, '');
end
saveFigure(fig, outBase);
end
