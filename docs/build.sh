#!/bin/bash
#
# Builds docs/index.html (the xDEVS user's manual, published at
# https://iscar-ucm.github.io/xdevs/) from ../README.md (introduction) and
# the Markdown chapters of this folder. Requires pandoc (>= 3.0).
#
# Usage: docs/build.sh

set -e
cd "$(dirname "$0")"

CHAPTERS="2-devs.md 3-getting-started.md 4-building-models.md 5-advanced-features.md 6-examples.md"

{
	echo "# Introduction to xDEVS"
	echo
	# Skip the first line of the README (its main title)
	tail -n +2 ../README.md
	for chapter in $CHAPTERS; do
		echo
		cat "$chapter"
	done
} | pandoc -f gfm+tex_math_dollars -t html5 --standalone \
	--toc --toc-depth=2 \
	--mathjax=https://cdn.jsdelivr.net/npm/mathjax@3/es5/tex-chtml-full.js \
	--metadata title="xDEVS user's manual" \
	--metadata author="José L. Risco-Martín" \
	--metadata keywords="devs, simulation, xdevs, discrete event system" \
	--metadata lang=en \
	--css css/manual.css \
	-o index.html

echo "docs/index.html generated"
