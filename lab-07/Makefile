REPORT := report/src
FIGURES := $(REPORT)/output/figures
PYTHON ?= python3

.DEFAULT_GOAL := report
.PHONY: build run test measure figures report clean help

build: ## Собрать программу
	swift build

run: ## Показать справку
	swift run lab07 --help

test: ## Проверить позиции и счётчики
	swift test

measure: ## Провести замеры для обоих режимов поиска
	mkdir -p $(FIGURES)
	swift run -c release lab07 --study > $(FIGURES)/study.tsv.tmp
	mv $(FIGURES)/study.tsv.tmp $(FIGURES)/study.tsv

figures: measure ## Проверить результаты и подготовить гистограммы и таблицы
	$(PYTHON) $(REPORT)/tools/results.py $(FIGURES)/study.tsv data

report: test figures ## Собрать отчёт с пересчётом результатов
	cd $(REPORT) && latexmk -xelatex -interaction=nonstopmode -halt-on-error -outdir=output report.tex
	cp $(REPORT)/output/report.pdf report/report.pdf

clean: ## Удалить промежуточные файлы
	swift package clean
	cd $(REPORT) && latexmk -c -outdir=output report.tex

help: ## Показать доступные команды
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F ':.*## ' '{printf "  %-9s %s\n", $$1, $$2}'
