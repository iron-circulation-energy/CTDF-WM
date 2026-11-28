function [net, meta] = buildVelocityNet(dimX, dimW, cfg, seed)
%BUILDVELOCITYNET Velocity-field network parameters: residual MLP + FiLM conditioning, stored as a flat parameter structure (dlarray).
%   Architecture (functional model, equivalent to dlnetwork, convenient for structure-parameter differentiation and AdamW updates):
%     Condition encoding c = W_c2·mish(W_c1·[cond; w] + b_c1) + b_c2         (cond = [X_s; log(c/cRef)], dCond dimensions)
%     Time encoding τ = W_t2·mish(W_t1·sinusoid(t) + b_t1) + b_t2         (dT-dimensional sinusoidal embedding → dCond dimensions)
%     e = [c; τ] (2·dCond dimensions)
%     Backbone h = W_in·X_t + b_in; residual block b:
%         ĥ = LN(h)·(1 + W_g·e + b_g) + (W_β·e + b_β)，h ← h + W_2·mish(W_1·ĥ + b_1) + b_2
%     Output v = W_out·LN(h) + b_out (D dimensions)
%   Initialization: Glorot uniform; set the final W_2 in each residual block to zero (initial identity mapping), and scale W_out by 0.01.
%   meta: dimensions and configuration (dimX = D, dimCond = D + 1, dimW is the policy-embedding dimension).

rs = RandStream('twister', 'Seed', seed);
W = cfg.width;
dC = cfg.dCond;
dT = cfg.dT;
dimCond = dimX + 1;
prec = cfg.precision;
net = struct();
net.Wc1 = glorot(dC, dimCond + dimW, rs);  net.bc1 = zeros(dC, 1);
net.Wc2 = glorot(dC, dC, rs);              net.bc2 = zeros(dC, 1);
net.Wt1 = glorot(dC, dT, rs);              net.bt1 = zeros(dC, 1);
net.Wt2 = glorot(dC, dC, rs);              net.bt2 = zeros(dC, 1);
net.Win = glorot(W, dimX, rs);             net.bin = zeros(W, 1);
for b = 1:cfg.nBlocks
    net.(sprintf('Wg%d', b)) = glorot(W, 2 * dC, rs) * 0.1;  net.(sprintf('bg%d', b)) = zeros(W, 1);
    net.(sprintf('Wb%d', b)) = glorot(W, 2 * dC, rs) * 0.1;  net.(sprintf('bb%d', b)) = zeros(W, 1);
    net.(sprintf('W1%d', b)) = glorot(W, W, rs);             net.(sprintf('b1%d', b)) = zeros(W, 1);
    net.(sprintf('W2%d', b)) = zeros(W, W);                  net.(sprintf('b2%d', b)) = zeros(W, 1);
end
net.Wout = glorot(dimX, W, rs) * 0.01;     net.bout = zeros(dimX, 1);
fn = fieldnames(net);
for m = 1:numel(fn)
    net.(fn{m}) = dlarray(cast(net.(fn{m}), prec));
end
meta.dimX = dimX;
meta.dimCond = dimCond;
meta.dimW = dimW;
meta.width = W;
meta.dCond = dC;
meta.dT = dT;
meta.nBlocks = cfg.nBlocks;
meta.precision = prec;
meta.weightFields = fn(startsWith(fn, 'W'));
end

function A = glorot(nOut, nIn, rs)
lim = sqrt(6 / (nIn + nOut));
A = (2 * rand(rs, nOut, nIn) - 1) * lim;
end
