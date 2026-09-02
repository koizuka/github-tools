#!/bin/bash
# 複数リポジトリの released/merged/active をまとめて出力するラッパー。
# list-prs.sh への追加オプション（--since / --days / --weeks 等）はそのまま透過する。
echo - released
./list-prs.sh released --repo n-air-app/n-air-app --repo n-air-app/private "$@" | sed 's/^/  /'
echo - merged
./list-prs.sh merged --repo n-air-app/n-air-app "$@" | sed 's/^/  /'
echo - active
./list-prs.sh active --repo n-air-app/n-air-app "$@" | sed 's/^/  /'
./list-prs.sh active --repo n-air-app/private "$@" | sed 's/^/  /'
