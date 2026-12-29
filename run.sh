#!/bin/sh
set -eu
cd "$(dirname "$0")"

name=$(./scripts/app-name.swift name)
./build.sh
open -g "dist/$name.app"
