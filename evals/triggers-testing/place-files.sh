#!/usr/bin/env bash
set -eu
fixtures="$(dirname "$0")/../fixtures"
cp -R "$fixtures/bookshelf-server" .
