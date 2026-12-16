#!/bin/sh
# Tests for `review-report.sh`. Builds throwaway repositories in a temporary directory, isolated from the user's
# git config and identity, and deletes them on exit. Run: sh review-report.test.sh
set -eu

script="$(cd "$(dirname "$0")" && pwd)/review-report.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

export HOME="$work/home" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export XDG_CONFIG_HOME="$HOME/.config"
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.invalid
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.invalid

tab=$(printf '\t')
checks=0
failures=0

# Runs `scope` with the given arguments in the current directory; sets $out (stdout and stderr) and $status.
run() {
	if out=$(sh "$script" scope "$@" 2>&1); then
		status=0
	else
		status=$?
	fi
}

fail() {
	failures=$((failures + 1))
	printf 'FAIL %s: %s\n%s\n\n' "$1" "$2" "$out"
}

expect() {
	checks=$((checks + 1))
	case "$out" in
	*"$2"*) ;;
	*) fail "$1" "missing \"$2\"" ;;
	esac
}

expect_not() {
	checks=$((checks + 1))
	case "$out" in
	*"$2"*) fail "$1" "unexpected \"$2\"" ;;
	esac
}

expect_status() {
	checks=$((checks + 1))
	[ "$status" -eq "$2" ] || fail "$1" "exit status $status, expected $2"
}

commit() {
	git add -A
	git commit -q -m "$1"
}

# main: README.md, src/a.php. feature: changes src/a.php, adds components/Button.tsx. Then uncommitted changes on top.
repo="$work/repo"
git init -q -b main "$repo"
cd "$repo"
mkdir src
echo one >src/a.php
echo base >README.md
mkdir 'my dir'
echo base >'my dir/tracked.txt'
echo base >"it's \$5; today.txt"
echo base >'items[1].txt'
echo base >items1.txt
commit base
base_commit=$(git rev-parse --short HEAD)
main_head=$(git rev-parse HEAD)
git branch develop
git switch -q -c feature
echo two >>src/a.php
mkdir components
echo button >components/Button.tsx
commit feature
feature_head=$(git rev-parse HEAD)
echo dirty >>README.md
echo new >src/new.php
echo spaced >"my dir/file.txt"
echo dirty >>'my dir/tracked.txt'
echo dirty >>"it's \$5; today.txt"
echo dirty >>'items[1].txt'
echo unrelated >>items1.txt
echo odd >odd..name

run
expect_status "no scope" 0
expect "no scope" "Scope: all uncommitted changes"
expect "no scope" "Context: working tree"
expect "no scope" "Reviewed branch: feature"
expect "no scope" "Reviewed HEAD: $feature_head"
expect "no scope" "Diff: git diff HEAD"
expect "no scope" "Untracked files: included"
expect "no scope" "M${tab}README.md"
expect "no scope" "??${tab}src/new.php"
expect "no scope" "??${tab}my dir/file.txt"
expect "no scope" "Frontend files: none"
expect_not "no scope" "src/a.php"

run "branch main"
expect_status "branch with base" 0
expect "branch with base" "Scope: branch against main (merge base $base_commit)"
expect "branch with base" "Diff: git diff $base_commit"
expect "branch with base" "M${tab}src/a.php"
expect "branch with base" "A${tab}components/Button.tsx"
expect "branch with base" "M${tab}README.md"
expect "branch with base" "??${tab}src/new.php"
expect "branch with base" "Frontend files:
components/Button.tsx"

# Both review commands translate "this branch against develop" to this scope.
run "branch develop"
expect_status "branch develop" 0
expect "branch develop" "Context: working tree"
expect "branch develop" "Diff base: $main_head"
expect "branch develop" "A${tab}components/Button.tsx"
expect "branch develop" "M${tab}README.md"
expect "branch develop" "??${tab}src/new.php"

run branch
expect_status "branch without default base" 1
expect "branch without default base" "branch <base>"

git update-ref refs/remotes/origin/main main
run branch
expect_status "branch with default base" 0
expect "branch with default base" "Scope: branch against origin/main (merge base $base_commit)"

run "branch nope"
expect_status "branch with unknown base" 1
expect "branch with unknown base" "Unknown base: nope"

run "main...feature"
expect_status "range" 0
expect "range" "Scope: range main...feature"
expect "range" "Diff: git diff $main_head..$feature_head"
expect "range" "Context: commit $feature_head"
expect "range" "Untracked files: not part of this scope"
expect "range" "A${tab}components/Button.tsx"
expect_not "range" "README.md"
expect_not "range" "??"

run "develop...HEAD"
expect "range with dirty HEAD" "Context: commit $feature_head"
expect "range with dirty HEAD" "Reviewed branch: feature"
expect_not "range with dirty HEAD" "README.md"
expect_not "range with dirty HEAD" "src/new.php"

run 'main...'
expect "implicit right endpoint" "Context: commit $feature_head"

run 'feature..origin/main'
expect_status "other branch" 0
expect "other branch" "Checkout branch: feature @ $feature_head"
expect "other branch" "Reviewed branch: main"
expect "other branch" "Reviewed HEAD: $main_head"
expect "other branch" "Context: commit $main_head"
expect "other branch" "Diff: git diff $feature_head..$main_head"
expect "other branch" "D${tab}components/Button.tsx"

report=$(sh "$script" new review 'feature..origin/main')
printf 'Reviewed HEAD: %s\n' "$main_head" >"$report"
out=$(sh "$script" show)
expect "checkout does not own the report" "No review report found for feature."
git worktree add -q "$work/main" main
out=$(cd "$work/main" && sh "$script" show)
expect "target worktree finds the report" "Report file: $report"
expect "target worktree finds the report" "Reviewed HEAD: $main_head"

run main
expect_status "ref" 0
expect "ref" "Scope: ref main against the working tree"
expect "ref" "Context: working tree"
expect "ref" "Diff: git diff main"
expect "ref" "M${tab}README.md"
expect_not "ref" "??"

run src
expect_status "path" 0
expect "path" "Context: working tree"
expect "path" "Scope: uncommitted changes in src"
expect "path" "Diff: git diff HEAD -- src"
expect "path" "??${tab}src/new.php"
expect_not "path" "README.md"

run "my dir"
expect "path with a space" "??${tab}my dir/file.txt"
expect "path with a space" "Diff: git diff HEAD -- 'my dir'"

# Execute only the diff line for these known test paths. Quoting has to survive a shell round trip.
for path in 'my dir/tracked.txt' "it's \$5; today.txt" 'items[1].txt'; do
	run "$path"
	expect_status "$path" 0
	expect "$path" "M${tab}$path"
	expect_not "$path" "M${tab}items1.txt"
	diff_command=$(printf '%s\n' "$out" | sed -n 's/^Diff: //p')
	expected=$(git --literal-pathspecs diff HEAD -- "$path")
	checks=$((checks + 1))
	if ! actual=$(sh -c "$diff_command") || [ -z "$expected" ] || [ "$actual" != "$expected" ]; then
		fail "$path" "printed diff failed or selected the wrong files"
	fi
done

run odd..name
expect "path that looks like a range" "Scope: uncommitted changes in odd..name"

run nope
expect_status "unknown scope" 1
expect "unknown scope" "Not a path, ref, or range: nope"

cd src
run
expect "from a subdirectory" "M${tab}README.md"
expect "from a subdirectory" "??${tab}my dir/file.txt"
cd "$repo"

# A merge commit's own changes, as /review gets them for a merged branch: <merge>^1...<merge>^2.
merge_repo="$work/merge"
git init -q -b main "$merge_repo"
cd "$merge_repo"
echo base >base.txt
commit base
git switch -q -c topic
echo topic >topic.txt
commit topic
git switch -q main
echo main >main.txt
commit main
git merge -q --no-ff -m merge topic

run "HEAD^1...HEAD^2"
expect_status "merge commit range" 0
expect "merge commit range" "Diff base: $(git rev-parse HEAD~2)"
expect "merge commit range" "Context: commit $(git rev-parse HEAD^2)"
expect "merge commit range" "A${tab}topic.txt"
expect_not "merge commit range" "main.txt"

run
expect "no changes" "Changed files: none"

if [ "$failures" -eq 0 ]; then
	echo "ok: $checks checks passed"
else
	echo "$failures of $checks checks failed" >&2
	exit 1
fi
