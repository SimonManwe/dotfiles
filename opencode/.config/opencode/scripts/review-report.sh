#!/bin/sh
# Review report paths, used by /review, /review-deep and /fix-review.
# Layout: <documents>/reviews/<repository>/<ticket or branch>/<YYYY-MM-DD_HHMMSS>-<review|deep>/report.md
# <repository> is the main checkout's directory name, so worktrees of one repository share it. Each run folder records
# the reviewed branch in `branch`, so `show` keeps branches of the same ticket apart. In projects that have
# vendor/bin/review-facts (Spryker), `new` also writes its facts to <run>/facts.
set -eu

usage() {
	echo "usage: review-report.sh new <review|deep> [scope] | show | base" >&2
	exit 2
}

documents=$(xdg-user-dir DOCUMENTS 2>/dev/null || true)
if [ -z "$documents" ] || [ "$documents" = "$HOME" ]; then
	documents="$HOME/Documents"
fi
common_dir=$(git rev-parse --path-format=absolute --git-common-dir)
repository_dir="$documents/reviews/$(basename "$(dirname "$common_dir")")"

checked_out_branch() {
	branch=$(git rev-parse --abbrev-ref HEAD)
	if [ "$branch" = HEAD ]; then
		branch="detached-$(git rev-parse --short HEAD)"
	fi
	printf '%s\n' "$branch"
}

# Branch name without its remote: origin/feat/x -> feat/x.
without_remote() {
	name=$1
	for remote in $(git remote); do
		case "$name" in
		"$remote"/*)
			name=${name#"$remote"/}
			break
			;;
		esac
	done
	printf '%s\n' "$name"
}

# The reviewed branch: the part after the dots of a range (A...B or A..B), unless the scope is an existing path.
# The checked-out branch when there is no range, or its end is empty or resolves to the checked-out commit.
reviewed_branch() {
	head=
	case "${1:-}" in
	*..*) [ -e "$1" ] || head=${1##*..} ;;
	esac
	if [ -z "$head" ] || [ "$(git rev-parse -q --verify "$head^{commit}" || true)" = "$(git rev-parse HEAD)" ]; then
		head=$(checked_out_branch)
	fi
	without_remote "$head"
}

# First ticket key in the branch name (OS-10505), otherwise the branch name, usable as a folder name.
key_for() {
	ticket=$(printf '%s\n' "$1" | grep -oE '[A-Z][A-Z0-9]+-[0-9]+' | head -n 1)
	if [ -n "$ticket" ]; then
		printf '%s\n' "$ticket"
		return
	fi
	printf '%s' "$1" | tr -c 'A-Za-z0-9._-' '-'
	printf '\n'
}

# Base branch for the `branch` scope: the first remote default branch that exists, otherwise `none`.
default_base() {
	for ref in origin/HEAD origin/main origin/master origin/develop; do
		if git rev-parse --verify --quiet "$ref" >/dev/null; then
			git rev-parse --abbrev-ref "$ref"
			return
		fi
	done
	echo none
}

# Runs vendor/bin/review-facts for the scope into <run>/facts and prints exactly one `Facts:` line. Never fails.
# Scopes: none, `branch [<base>]`, a range `A...B` or `A..B`, a single ref, or a path (skipped: the tool can't
# limit the diff to it).
facts() {
	facts_scope=$1
	facts_dir=$2
	facts_tool="$(git rev-parse --show-toplevel)/vendor/bin/review-facts"
	if [ ! -x "$facts_tool" ]; then
		echo "Facts: skipped (vendor/bin/review-facts not found)"
		return
	fi
	facts_head=
	facts_working_tree=1
	case "$facts_scope" in
	"")
		facts_base=HEAD
		;;
	branch | "branch "*)
		facts_base=$(printf '%s\n' "${facts_scope#branch}" | tr -d '[:space:]')
		[ -n "$facts_base" ] || facts_base=$(default_base)
		if [ "$facts_base" = none ]; then
			echo "Facts: skipped (no default base)"
			return
		fi
		;;
	*..*)
		if [ -e "$facts_scope" ]; then
			echo "Facts: skipped (path scope)"
			return
		fi
		facts_base=${facts_scope%%..*}
		facts_head=${facts_scope##*..}
		facts_base=${facts_base:-HEAD}
		facts_head=${facts_head:-HEAD}
		facts_working_tree=0
		;;
	*)
		if ! git rev-parse -q --verify "$facts_scope^{commit}" >/dev/null; then
			echo "Facts: skipped (path scope)"
			return
		fi
		facts_base=$facts_scope
		;;
	esac
	facts_note=
	if [ "$facts_working_tree" = 1 ] && [ -n "$(git ls-files --others --exclude-standard | head -n 1)" ]; then
		facts_note=" (untracked files not analysed)"
	fi
	mkdir -p "$facts_dir"
	set -- --base "$facts_base" --out "$facts_dir"
	[ -z "$facts_head" ] || set -- "$@" --head "$facts_head"
	[ "$facts_working_tree" = 0 ] || set -- "$@" --working-tree
	if "$facts_tool" "$@" >"$facts_dir/review-facts.log" 2>&1 && [ -f "$facts_dir/facts.md" ]; then
		echo "Facts: $facts_dir/facts.md$facts_note"
	else
		echo "Facts: failed ($(grep -v '^[[:space:]]*$' "$facts_dir/review-facts.log" | tail -n 1))"
	fi
}

case "${1:-}" in
new)
	[ $# -ge 2 ] || usage
	kind=$2
	case "$kind" in
	review | deep) ;;
	*) usage ;;
	esac
	shift 2
	branch=$(reviewed_branch "${1:-}")
	run_dir="$repository_dir/$(key_for "$branch")/$(date +%Y-%m-%d_%H%M%S)-$kind"
	mkdir -p "$run_dir"
	printf '%s\n' "$branch" >"$run_dir/branch"
	printf '%s/report.md\n' "$run_dir"
	facts "${1:-}" "$run_dir/facts"
	;;
base)
	default_base
	;;
show)
	branch=$(checked_out_branch)
	run_dir=$(find "$repository_dir/$(key_for "$branch")" -mindepth 2 -maxdepth 2 -name branch 2>/dev/null | sort -r |
		while IFS= read -r file; do
			if [ -f "${file%/branch}/report.md" ] && [ "$(cat "$file")" = "$branch" ]; then
				printf '%s\n' "${file%/branch}"
				break
			fi
		done)
	if [ -z "$run_dir" ]; then
		echo "No review report found for $branch."
		exit 0
	fi
	echo "Report file: $run_dir/report.md"
	echo
	cat "$run_dir/report.md"
	;;
*)
	usage
	;;
esac
