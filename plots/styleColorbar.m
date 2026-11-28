function styleColorbar(cb, S, label)
%STYLECOLORBAR Colorbar styling: no border, outward ticks, gray tick labels, dark label.

cb.Box = 'off';
cb.TickDirection = 'out';
cb.LineWidth = 0.6;
cb.Color = S.tick;
cb.FontName = S.font;
cb.FontSize = S.fs - 0.5;
if nargin >= 3 && ~isempty(label)
    cb.Label.String = label;
    cb.Label.Color = S.ink;
    cb.Label.FontName = S.font;
    cb.Label.FontSize = S.fs;
end
end
