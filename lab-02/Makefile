REPORT_SRC := report/src

.DEFAULT_GOAL := help
.PHONY: help build release run run-debug test report listings time-table schemes clean

help: ## Список целей
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F ':.*## ' '{printf "  %-12s %s\n", $$1, $$2}'

build: ## Debug-сборка
	swift build

release: ## Release-сборка
	swift build -c release

run: ## Запуск программы (release, для корректных замеров времени)
	swift run -c release

run-debug: ## Запуск программы (debug, с печатью промежуточных данных)
	swift run

test: ## Модульные тесты
	swift test

report: listings time-table ## Сборка отчёта в report/report.pdf
	cd $(REPORT_SRC) && latexmk

listings: ## Листинги отчёта из исходного кода
	python3 $(REPORT_SRC)/gen-listings.py

time-table: ## Таблицы времени из TimeTestResult/*.csv
	python3 $(REPORT_SRC)/gen-time-table.py

schemes: ## Экспорт схем алгоритмов из algo.drawio в PDF
	$(REPORT_SRC)/export-algo.sh

clean: ## Удаление артефактов сборки (report.pdf сохраняется)
	swift package clean
	cd $(REPORT_SRC) && latexmk -c
