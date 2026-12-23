REPORT_DIR := report/src
FIGURES_DIR := $(REPORT_DIR)/output/figures
PLOT_VENV := .build/report-venv
PLOT_PYTHON := $(PLOT_VENV)/bin/python
PLOT_REQUIREMENTS := report/requirements.txt
PYTHON ?= python3

.DEFAULT_GOAL := report
.PHONY: report figures clean help

report: figures ## Сгенерировать графики и собрать РПЗ (report/report.pdf)
	cd $(REPORT_DIR) && latexmk -xelatex -interaction=nonstopmode -halt-on-error -outdir=output report.tex
	cp $(REPORT_DIR)/output/report.pdf report/report.pdf

figures: $(PLOT_VENV)/.installed ## Пересчитать параметры и сгенерировать рисунки и таблицы
	mkdir -p $(FIGURES_DIR)
	swift run -c release lab06 --study > $(FIGURES_DIR)/study.tsv.tmp
	mv $(FIGURES_DIR)/study.tsv.tmp $(FIGURES_DIR)/study.tsv
	MPLCONFIGDIR=$(PLOT_VENV)/mplconfig $(PLOT_PYTHON) $(REPORT_DIR)/tools/plot_maps.py data/flight-graphs.json $(FIGURES_DIR)
	MPLCONFIGDIR=$(PLOT_VENV)/mplconfig $(PLOT_PYTHON) $(REPORT_DIR)/tools/plot_study.py $(FIGURES_DIR)/study.tsv $(FIGURES_DIR)

$(PLOT_VENV)/.installed: $(PLOT_REQUIREMENTS)
	$(PYTHON) -m venv $(PLOT_VENV)
	$(PLOT_PYTHON) -m pip install --disable-pip-version-check -r $(PLOT_REQUIREMENTS)
	touch $@

clean: ## Удалить служебные файлы LaTeX (report.pdf остаётся)
	cd $(REPORT_DIR) && latexmk -c -outdir=output report.tex

help: ## Показать список целей
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F ':.*## ' '{printf "  %-8s %s\n", $$1, $$2}'
