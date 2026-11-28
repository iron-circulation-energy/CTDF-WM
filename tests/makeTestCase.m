function C = makeTestCase()
%MAKETESTCASE Small unit-test case: smoke-test topology, one synthetic weather year (shared by training/validation/testing), 20 bootstrap repetitions, no parallelism.

p = params_default('smoke');
p.weather.Y = 1;
p.weather.train = 1;
p.weather.val = 1;
p.weather.test = 1;
p.stats.bootB = 20;
p.data.useParfor = false;
C = buildCase(p);
end
