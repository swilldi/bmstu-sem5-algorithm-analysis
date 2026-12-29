RESULTS := report/src/TmpTimeTestResult
SIZES := 500 1000 1500 2000 2500
REPEATS ?= 7
WORKERS ?= 3
OUT ?= runs/$(shell date +%Y%m%d-%H%M%S)
PYTHON ?= python3
XELATEX := xelatex -interaction=nonstopmode -halt-on-error -output-directory=output

.PHONY: build release test dataset run measure report
build:
	swift build

release:
	swift build -c release

test:
	swift test

dataset:
	mkdir -p data/input
	@for n in $(SIZES); do head -n $$n data/steam-sample.csv > data/input/steam-$$n.csv || exit 1; done

run: dataset release
	LAB05_WORKERS=$(WORKERS) .build/release/lab05 pipeline "$(OUT)" $(foreach n,$(SIZES),data/input/steam-$(n).csv)

measure: dataset test release
	LAB05_WORKERS=$(WORKERS) .build/release/lab05 benchmark data/input $(RESULTS) $(REPEATS)

report:
	mkdir -p report/src/output
	$(PYTHON) report/src/tools/results.py $(RESULTS) report/src/output
	cd report/src && $(XELATEX) report.tex > output/build.log && $(XELATEX) report.tex > output/build.log
	cp report/src/output/report.pdf report/report.pdf
