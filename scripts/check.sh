#!/bin/sh
# Runs Ledger's module checker on this repository: validates the manifest the
# way Ledger does, then (with TEST_DATABASE_URL) loads the module into a real
# Ledger on a scratch database and calls its routes.
#
#   sh scripts/check.sh [--serve 8098]
#
# Needs a Ledger checkout: $LEDGER_DIR, a sibling directory (../Accounting,
# ../Bookeeping, ../ledger), or it shallow-clones mastifdogo/Bookeeping.
# Uses the checker at tools/modules/check-module.ts, or
# .claude/skills/ledger-module/scripts/check-module.ts in older Ledger checkouts.
set -eu
repo=$(cd "$(dirname "$0")/.." && pwd)
checkers="tools/modules/check-module.ts .claude/skills/ledger-module/scripts/check-module.ts"
# Prints the checker path in a Ledger checkout, or nothing.
find_checker() {
	for c in $checkers; do
		if [ -f "$1/$c" ]; then
			echo "$c"
			return
		fi
	done
}
ledger=${LEDGER_DIR:-}
if [ -z "$ledger" ]; then
	for d in "$repo/../Accounting" "$repo/../Bookeeping" "$repo/../ledger" "$repo/../../Accounting" "${TMPDIR:-/tmp}/ledger-for-modules"; do
		if [ -n "$(find_checker "$d")" ]; then
			ledger=$(cd "$d" && pwd)
			break
		fi
	done
fi
if [ -z "$ledger" ]; then
	ledger="${TMPDIR:-/tmp}/ledger-for-modules"
	echo "Cloning Ledger into $ledger (set LEDGER_DIR to use another checkout)" >&2
	git clone --quiet --depth 1 https://github.com/mastifdogo/Bookeeping "$ledger"
fi
checker=$(find_checker "$ledger")
[ -n "$checker" ] || { echo "$ledger has neither tools/modules/check-module.ts nor .claude/skills/ledger-module/scripts/check-module.ts; update that Ledger checkout" >&2; exit 2; }
[ -d "$ledger/backend/node_modules" ] || (cd "$ledger/backend" && npm ci --silent)
exec node "$ledger/$checker" "$repo" "$@"
