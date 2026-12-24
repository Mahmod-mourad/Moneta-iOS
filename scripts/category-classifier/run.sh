#!/usr/bin/env bash
# Trains a Create ML text classifier on the Mac and scores it on the app's category fixtures (ADR 022).
set -euo pipefail
cd "$(dirname "$0")/../.."
out="$(mktemp -d)"
xcrun swiftc -O -swift-version 5 -o "$out/classifier" scripts/category-classifier/main.swift \
  scripts/category-classifier/TrainingNames.swift \
  Packages/Features/Insights/Tests/InsightsTests/CategoryFixtures.swift
"$out/classifier" "${1:-maxent}"
