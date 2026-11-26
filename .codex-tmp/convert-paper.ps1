$ErrorActionPreference = 'Stop'

$repo = Split-Path -Parent $PSScriptRoot
$sourcePath = Join-Path $PSScriptRoot 'tposarXiv3.tex'
$outputDir = Join-Path $PSScriptRoot 'converted-paper'

New-Item -ItemType Directory -Force -Path $outputDir | Out-Null

$source = Get-Content -LiteralPath $sourcePath -Raw
$documentStart = $source.IndexOf('\begin{document}')
$documentEndMarker = '\end{document}'
$documentEnd = $source.IndexOf($documentEndMarker, $documentStart)
if ($documentStart -lt 0 -or $documentEnd -lt 0) {
    throw 'Could not locate the document body in the uploaded source.'
}
$body = $source.Substring($documentStart + '\begin{document}'.Length, $documentEnd - ($documentStart + '\begin{document}'.Length))

# Replace the AMSArt front matter with the same information expressed using
# the title format of the Operator-Algebraic-Self-Testing project.
$abstractStart = $body.IndexOf('\begin{abstract}')
$abstractEnd = $body.IndexOf('\end{abstract}', $abstractStart)
$makeTitle = $body.IndexOf('\maketitle', $abstractEnd)
if ($abstractStart -lt 0 -or $abstractEnd -lt 0 -or $makeTitle -lt 0) {
    throw 'Could not locate the title and abstract blocks.'
}
$abstractBlock = $body.Substring($abstractStart, ($abstractEnd + '\end{abstract}'.Length) - $abstractStart)
$afterMakeTitle = $body.Substring($makeTitle + '\maketitle'.Length)

$frontMatter = @'

\title{Tensor products of operator systems}
\author{Ali Kavruk, Vern I.~Paulsen, Ivan G.~Todorov, and Mark Tomforde}
\date{December 12, 2009, revised February 10, 2011}

\maketitle

\begin{center}
\small
\begin{tabular}{c}
Ali Kavruk, Department of Mathematics, University of Houston, Houston, Texas 77204-3476, U.S.A.\\
\texttt{kavruk@math.uh.edu}\\[1ex]
Vern I.~Paulsen, Department of Mathematics, University of Houston, Houston, Texas 77204-3476, U.S.A.\\
\texttt{vern@math.uh.edu}\\[1ex]
Ivan G.~Todorov, Department of Pure Mathematics, Queen's University Belfast, Belfast BT7 1NN, United Kingdom.\\
\texttt{i.todorov@qub.ac.uk}\\[1ex]
Mark Tomforde, Department of Mathematics, University of Houston, Houston, Texas 77204-3476, U.S.A.\\
\texttt{tomforde@math.uh.edu}
\end{tabular}

\medskip
\parbox{0.92\textwidth}{\footnotesize The first and second authors were supported by NSF grant
DMS-0600191. The third author was supported by EPSRC grant D050677/1.
The fourth author was supported by NSA Grant H98230-09-1-0036.}
\end{center}

'@

$body = $frontMatter + $abstractBlock + $afterMakeTitle

# Use the project's notation for calligraphic and blackboard-bold letters.
$body = [regex]::Replace($body, '\\cl\s*\{OS\}', '\mathcal{OS}')
foreach ($letter in @('A','B','C','D','F','H','I','L','O','R','S','T','X','Y')) {
    $body = [regex]::Replace($body, '\\cl\s*(?:\{' + $letter + '\}|' + $letter + ')', '\' + $letter + 's{}')
}
foreach ($letter in @('C','N','R')) {
    $body = [regex]::Replace($body, '\\bb\s*(?:\{' + $letter + '\}|' + $letter + ')(?![A-Za-z])', '\' + $letter)
}

# Map source-local notation to the commands already used by the project, or
# to explicit paper-local names where the project already uses the old name
# for a different purpose.
$macroMap = [ordered]@{
    'linj' = 'eltensorlabel'
    'rinj' = 'ertensorlabel'
    'inj'  = 'etensorlabel'
    'comm' = 'commutingtensorlabel'
    'ttt'  = 'transposesymbol'
    'nph'  = 'varphi'
    'cp'   = 'LCP'
    'id'   = 'Id'
}
foreach ($oldName in $macroMap.Keys) {
    $newName = $macroMap[$oldName]
    $body = [regex]::Replace($body, '\\' + $oldName + '(?![A-Za-z@])', '\' + $newName)
}

# Use the project's C-star notation while retaining the paper's wording.
$body = $body.Replace('C^*', '\dual{C}')
$body = $body.Replace('C*-', '\(\dual{C}\)-')

# The source has one three-vertex Xy-pic diagram. Re-express it with the
# tikz-cd package already loaded by the shared preamble.
$body = [regex]::Replace(
    $body,
    '\$\$\\xymatrix\{\s*\\bullet\s+\\ar@\{-\}\[r\]\s*&\s*\\bullet\s+\\ar@\{-\}\[r\]\s*&\s*\\bullet\s*\}\$\$',
    '\[\begin{tikzcd} \bullet \arrow[r, dash] & \bullet \arrow[r, dash] & \bullet \end{tikzcd}\]'
)

# Convert the source's AMS theorem syntax to the project's tcolorbox theorem
# syntax. Existing titles and labels are retained verbatim.
$theoremPattern = '\\begin\{(?<env>definition|theorem|lemma|proposition|corollary|remark|example|conjecture)\}(?<opt>\[[^\]]*\])?\s*(?:\\label\{(?<label>[^}]*)\})?'
$body = [regex]::Replace($body, $theoremPattern, {
    param($match)
    $env = $match.Groups['env'].Value
    $title = ''
    if ($match.Groups['opt'].Success) {
        $title = $match.Groups['opt'].Value.Trim('[', ']')
    }
    $label = $match.Groups['label'].Value
    return '\begin{' + $env + '}{' + $title + '}{' + $label + '}'
})

# Normalize the paper's older direct proof macros to the proof environment
# used by the project preamble.
$body = [regex]::Replace($body, '(?m)^(?<indent>\s*)\\proofofth\s*', '${indent}\begin{proof}[Proof of the Theorem] ')
$body = [regex]::Replace($body, '(?m)^(?<indent>\s*)\\fproof\s*', '${indent}\begin{proof}[First proof] ')
$body = [regex]::Replace($body, '(?m)^(?<indent>\s*)\\sproof\s*', '${indent}\begin{proof}[Second proof] ')
$body = [regex]::Replace($body, '(?m)^(?<indent>\s*)\\proofcl\s*', '${indent}\begin{proof}[Proof of the Claim] ')
$body = [regex]::Replace($body, '(?m)^(?<indent>\s*)\\proof(?=\s)', '${indent}\begin{proof}')
$body = [regex]::Replace($body, '\\endproof(?![A-Za-z@])', '\end{proof}')

$projectCommands = @'
\newcommand{\PreOrdVect}{\text{PreOrdVec}}
\newcommand{\ArchOrdVect}{\prescript{}{\text{arch}}{\text{OrdVec}}}
\newcommand{\UniOrdVect}{\prescript{1}{}{\text{OrdVec}}}
\newcommand{\ArchUniOrdVect}{\prescript{1}{\text{arch}}{\text{OrdVec}}}
\newcommand{\StarVect}{\prescript{\star}{}{\text{Vec}_{\C}}}
\newcommand{\OrdStarVect}{\text{Ord}\prescript{\star}{}{\text{Vec}}}
\newcommand{\UniOrdStarVect}{\prescript{1}{}{\text{Ord}\prescript{\star}{}{\text{Vec}}}}
\newcommand{\ArchOrdStarVect}{\prescript{}{\text{arch}}{\text{Ord}\prescript{\star}{}{\text{Vec}}}}
\newcommand{\AOU}{\prescript{1}{\text{arch}}{\text{Ord}\prescript{\star}{}{\text{Vec}}}}

\newcommand{\FuncSys}{\text{FuncSys}}
\newcommand{\UniFuncSys}{\prescript{1}{}{\text{FuncSys}}}

\DeclareMathOperator{\CP}{\text{CP}}
\DeclareMathOperator{\LCP}{\text{cp}}
'@

$paperCommands = @'
% Paper-local tensor-product labels. These names avoid collisions with
% commands in the shared project preamble while preserving the source notation.
\DeclareMathOperator{\eltensorlabel}{el}
\DeclareMathOperator{\ertensorlabel}{er}
\DeclareMathOperator{\etensorlabel}{e}
\DeclareMathOperator{\commutingtensorlabel}{c}
\DeclareMathOperator{\OMIN}{OMIN}
\DeclareMathOperator{\OMAX}{OMAX}
\newcommand{\transposesymbol}{\mathrm{t}}
'@

$main = @"
% !TeX program = lualatex
\documentclass[10pt,twoside]{article}
\input{preamble.tex}
\numberwithin{equation}{section}

$projectCommands

$paperCommands

\begin{document}
$body
\end{document}
"@

Set-Content -LiteralPath (Join-Path $outputDir 'main.tex') -Value $main -Encoding utf8NoBOM
Set-Content -LiteralPath (Join-Path $outputDir 'original-source.tex') -Value $source -Encoding utf8NoBOM
Copy-Item -LiteralPath (Join-Path $repo 'preamble.tex') -Destination (Join-Path $outputDir 'preamble.tex') -Force
Copy-Item -LiteralPath (Join-Path $repo 'preamble.tex') -Destination (Join-Path $outputDir 'preamble-project-original.tex') -Force
Copy-Item -LiteralPath (Join-Path $repo 'generalbib.bib') -Destination (Join-Path $outputDir 'generalbib.bib') -Force

# The paper carries its own thebibliography environment. The shared preamble's
# biblatex loader is disabled only in the standalone copy so that the original
# bibliography and citation labels remain authoritative. An untouched copy of
# the project preamble is retained beside it.
$standalonePreamblePath = Join-Path $outputDir 'preamble.tex'
$standalonePreamble = Get-Content -LiteralPath $standalonePreamblePath -Raw
$standalonePreamble = $standalonePreamble.Replace(
    '\usepackage[backend=bibtex,style=numeric]{biblatex}',
    '% Standalone paper: biblatex disabled; the source supplies thebibliography.'
)
$standalonePreamble = $standalonePreamble.Replace(
    '\renewcommand*{\finalnamedelim}{\addcomma\addspace} % Forces authors'' names to be separated by comma, instead of "and"',
    '% Standalone paper: biblatex final-name delimiter customization disabled.'
)
$standalonePreamble = $standalonePreamble.Replace(
    '\addbibresource{generalbib}',
    '% Standalone paper: no external bibliography resource is required.'
)
Set-Content -LiteralPath $standalonePreamblePath -Value $standalonePreamble -Encoding utf8NoBOM

Write-Output $outputDir
