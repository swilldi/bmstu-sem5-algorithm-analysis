# Всегда собирать report.tex
@default_files = ('report.tex');

# XeLaTeX (в преамбуле fontspec)
$pdf_mode = 5;

# report.pdf на уровень выше (в report/), служебные файлы в .build/
$out_dir = '..';
$aux_dir = '.build';

# BibTeX и ugost2008-utf8.bst (копия без \endinput, иначе latexmk прерывает сборку)
$bibtex_use = 2;
ensure_path('BSTINPUTS', './/');
ensure_path('BIBINPUTS', './/');

set_tex_cmds('-interaction=nonstopmode -file-line-error %O %S');
