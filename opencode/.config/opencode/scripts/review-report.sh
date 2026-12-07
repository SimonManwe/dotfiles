#!/bin/sh
# Review report paths, used by /review, /review-deep and /fix-review.
# Layout: <documents>/reviews/<repository>/<ticket or branch>/<YYYY-MM-DD_HHMMSS>-<review|deep>/report.md
# <repository> is the main checkout's directory name, so worktrees of one repository share it. Each run folder records
# the reviewed branch in `branch`, so `show` keeps branches of the same ticket apart.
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
