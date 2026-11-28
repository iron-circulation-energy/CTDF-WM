function r = stateReward(S, ctx, prices)
%STATEREWARD Revalue physical cost quantities in the state using monetary weights.
%   Optional prices.carbon/h2 replace the state's carbon and hydrogen prices to convert rewards while holding physical outcomes fixed.
if nargin < 3
    prices = struct();
end
carbon = S(ctx.L.xi.carbon, :);
h2 = S(ctx.L.xi.h2, :);
if isfield(prices, 'carbon'), carbon = prices.carbon; end
if isfield(prices, 'h2'), h2 = prices.h2; end
r = -physicalQuantityCost(S(ctx.L.iZ, :), ctx, carbon, h2) / ctx.Cref;
end
