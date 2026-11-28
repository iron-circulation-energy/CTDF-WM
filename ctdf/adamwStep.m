function [net, avgG, avgSq, gnorm] = adamwStep(net, grads, avgG, avgSq, iter, lr, cfg, meta)
%ADAMWSTEP AdamW update: first apply decoupled weight decay θ ← θ − η·λ_wd·θ to weight matrices, then call adamupdate.
%   First clip gradients by global 2-norm to cfg.gradClip. Do not decay biases.

fn = fieldnames(grads);
sq = 0;
for m = 1:numel(fn)
    g = extractdata(grads.(fn{m}));
    sq = sq + sum(g(:) .^ 2);
end
gnorm = sqrt(double(gather(sq)));
if gnorm > cfg.gradClip
    scale = cfg.gradClip / gnorm;
    grads = dlupdate(@(g) g * scale, grads);
end
for m = 1:numel(meta.weightFields)
    f = meta.weightFields{m};
    net.(f) = net.(f) - lr * cfg.wd * net.(f);
end
[net, avgG, avgSq] = adamupdate(net, grads, avgG, avgSq, iter, lr, cfg.beta1, cfg.beta2, cfg.epsAdam);
end
