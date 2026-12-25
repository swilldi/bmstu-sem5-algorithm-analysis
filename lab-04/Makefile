REPORT_SRC := report/src
RESULTS := $(REPORT_SRC)/TimeTestResult/steam-results.json
STEAM_SOURCE ?= data/steam.csv
STEAM_SAMPLE := $(dir $(RESULTS))steam-sample.csv
REPEATS ?= 9
PYTHON ?= python3
XELATEX := xelatex -interaction=nonstopmode -halt-on-error -output-directory=output

.DEFAULT_GOAL := help
.PHONY: help build release run test dataset measure report clean

help:
	@printf '%s\n' 'build    Сборка Swift-пакета' 'release  Сборка с оптимизацией' 'run      Список команд программы' 'test     Функциональные тесты' 'dataset  Подготовка выборок Steam' 'measure  Тесты и замеры (REPEATS=9)' 'report   Сборка report/report.pdf' 'clean    Очистка промежуточных файлов'

build:
	swift build

release:
	swift build -c release

run:
	swift run lab04 --help

test:
	swift test

dataset:
	$(PYTHON) $(REPORT_SRC)/tools/steam_data.py "$(STEAM_SOURCE)" "$(STEAM_SAMPLE)"

measure: dataset test
	LAB04_TESTS_PASSED=1 swift run -c release lab04 benchmark "$(STEAM_SAMPLE)" $(REPEATS) $(RESULTS)

report:
	mkdir -p $(REPORT_SRC)/output
	$(PYTHON) $(REPORT_SRC)/tools/results.py $(RESULTS) $(REPORT_SRC)/output/results.tex
	cd $(REPORT_SRC) && $(XELATEX) report.tex > /dev/null && $(XELATEX) report.tex > /dev/null
	cp $(REPORT_SRC)/output/report.pdf report/report.pdf

clean:
	swift package clean
	rm -rf $(REPORT_SRC)/output
