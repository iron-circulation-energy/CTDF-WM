function c = nf_colors()
%NF_COLORS 全文统一配色：本文方法赭色，对比方法深蓝/青绿/浅蓝，固定策略灰；铁路线暖色，氢青绿/浅蓝，绿氨紫
c.ctdf  = [0.784 0.392 0.235];      % CTDF-WM
c.mpc   = [0.173 0.306 0.431];      % 随机 MPC
c.oracle= [0.420 0.373 0.553];      % 完全信息 MPC
c.step  = [0.243 0.565 0.537];      % 分段模型
c.flow  = [0.525 0.667 0.796];      % 无约束流
c.fixed = [0.627 0.627 0.627];      % 固定策略
c.FeL   = [0.784 0.392 0.235];      % 本地铁循环
c.FeX   = [0.878 0.690 0.384];      % 跨省铁路铁循环
c.FeT   = [0.478 0.200 0.118];      % 送端铁 + 特高压
c.H2S   = [0.243 0.565 0.537];      % 盐穴储氢
c.H2T   = [0.525 0.667 0.796];      % 储罐储氢
c.NH3L  = [0.420 0.298 0.604];      % 绿氨
c.station = [0.243 0.565 0.537];
c.hub   = [0.878 0.690 0.384];
c.plant = [0.784 0.392 0.235];
c.rail  = [0.33 0.33 0.35];
c.river = [0.30 0.52 0.74];
c.sea   = [0.86 0.91 0.95];
c.land  = nf_cm([0.843 0.898 0.788; 0.725 0.820 0.643; 0.847 0.812 0.620; 0.761 0.655 0.490; 0.612 0.510 0.408; 0.925 0.910 0.886], 256);
c.card  = nf_cm([0.000 0.135 0.304; 0.255 0.302 0.443; 0.490 0.486 0.471; 0.749 0.690 0.447; 0.996 0.910 0.208], 256);
c.methods = {'M1','M0','M2','M2o','M3','M4'};
c.methodName = {'CTDF-WM','Fixed policy','Stochastic MPC','MPC (perfect info.)','Stepwise model','Unconstrained flow'};
c.methodCol = [c.ctdf; c.fixed; c.mpc; c.oracle; c.step; c.flow];
c.routes = {'FeL','FeX','FeT','H2S','H2T','NH3L'};
c.routeName = {'Local iron loop','Cross-province iron','Sending-end iron + UHV','Salt-cavern hydrogen','Tank hydrogen','Green ammonia'};
c.routeCol = [c.FeL; c.FeX; c.FeT; c.H2S; c.H2T; c.NH3L];
c.routeShort = {'Local iron loop','Cross-province iron','Iron + UHV','Salt-cavern H_2','Tank H_2','Green ammonia'};
end

function m = nf_cm(anchor, n)
x = linspace(0, 1, size(anchor,1));  xi = linspace(0, 1, n);
m = [interp1(x, anchor(:,1), xi, 'pchip')', interp1(x, anchor(:,2), xi, 'pchip')', interp1(x, anchor(:,3), xi, 'pchip')'];
m = min(max(m, 0), 1);
end
