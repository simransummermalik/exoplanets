.PHONY: test audit validate explain-fpp sampling-compare faults check

test:
	swipl -q -s tests/run.pl

audit:
	./bin/exoproof audit kepler_10_b

validate:
	./bin/exoproof validate kepler_10_b

explain-fpp:
	./bin/exoproof explain-fpp kepler_10_b

sampling-compare:
	./bin/exoproof sampling-compare kepler_10_b

faults:
	swipl -q -s fault-campaigns/run_demo.pl

check: test
	./bin/exoproof audit kepler_10_b --term >/dev/null
	./bin/exoproof audit synthetic_eb_1 --term >/dev/null
	./bin/exoproof validate kepler_10_b >/dev/null
