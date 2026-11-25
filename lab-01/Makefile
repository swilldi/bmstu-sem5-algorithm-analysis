TARGET     := lab01
REPORT_DIR := report/src

.DEFAULT_GOAL := build
.PHONY: build debug run test report clean clean-report help

build: ## Собрать программу (release)
	swift build -c release

debug: ## Собрать программу (debug)
	swift build

run: ## Запустить программу
	swift run -c release $(TARGET)

test: ## Запустить тесты
	swift run -c release $(TARGET) --test

report: ## Собрать отчёт (report/report.pdf)
	cd $(REPORT_DIR) && latexmk

clean: clean-report ## Удалить все артефакты сборки (report.pdf остаётся)
	swift package clean

clean-report: ## Удалить служебные файлы LaTeX
	cd $(REPORT_DIR) && latexmk -c

help: ## Показать список целей
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F ':.*## ' '{printf "  %-13s %s\n", $$1, $$2}'
