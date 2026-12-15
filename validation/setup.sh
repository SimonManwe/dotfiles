#!/bin/sh
# Creates a throwaway repository with one reviewer validation case: the mock project as the only commit, the case's
# change applied on top and left uncommitted. Only mock-project/ is copied, so the expected findings in README.md never
# reach the reviewed repository.
set -eu

usage() {
	echo "usage: setup.sh <planted|clean>" >&2
	exit 2
}

[ $# -eq 1 ] || usage
case "$1" in
planted | clean) ;;
*) usage ;;
esac

validation_dir=$(cd "$(dirname "$0")" && pwd)
target="/tmp/opencode/validation-$1"
# Marks a repository this script created, so a rerun only ever replaces its own output.
marker=".git/validation-fixture"

if [ -e "$target" ]; then
	if [ ! -f "$target/$marker" ]; then
		echo "$target exists but was not created by setup.sh; remove it yourself." >&2
		exit 1
	fi
	rm -rf "$target"
fi

mkdir -p "$target"
cp -R "$validation_dir/mock-project/." "$target"
cd "$target"
git init -q -b main
git add -A
git -c user.name=validation -c user.email=validation@example.invalid commit -q -m "Order portal"
touch "$marker"
git apply "$validation_dir/changes/$1.patch"

echo "$target"
echo "Next: open OpenCode there and run /review or /review-deep without arguments."
