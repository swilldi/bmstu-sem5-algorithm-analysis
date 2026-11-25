.PHONY: report code test run

SRC = report/src
XELATEX = xelatex -interaction=nonstopmode -halt-on-error -output-directory=output

report: code
	cd $(SRC) && mkdir -p output && $(XELATEX) report.tex > /dev/null && $(XELATEX) report.tex > /dev/null
	cp $(SRC)/output/report.pdf report/report.pdf

# Фрагменты кода для листингов приложения А вырезаются по именам функций:
# listings выводит кириллицу из строк, пропущенных параметром firstline
code:
	mkdir -p $(SRC)/code
	python3 $(SRC)/tools/extract.py code/Algorithms/Algorithms.swift countNumbersBySumDigits > $(SRC)/code/iterative.swift
	python3 $(SRC)/tools/extract.py code/Algorithms/Algorithms.swift countNumbersBySumDigitsRecursive sumOverDigits > $(SRC)/code/recursive.swift
	python3 $(SRC)/tools/extract.py code/Algorithms/Algorithms.swift countNumbersBySumDigitsMatrix printMatrixOfCounts > $(SRC)/code/table.swift
	python3 $(SRC)/tools/extract.py test/Lab03Tests.swift > $(SRC)/code/tests.swift

test:
	swift test

run:
	swift run lab03
