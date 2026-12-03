#!/bin/sh
# Review report paths, used by /review, /review-deep and /fix-review.
# Layout: <documents>/reviews/<repository>/<ticket or branch>/<YYYY-MM-DD_HHMMSS>-<review|deep>/report.md
# <repository> is the main checkout's directory name, so worktrees of one repository share it.
set -eu

usage() {
	echo "usage: review-report.sh new <review|deep> [scope...] | show" >&2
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

# The reviewed branch: the part after the dots of a range (A...B or A..B), otherwise the checked-out branch.
reviewed_branch() {
	case "${1:-}" in
	*..*) head=${1##*..} ;;
	*) head= ;;
	esac
	if [ -z "$head" ] || [ "$head" = HEAD ]; then
		head=$(checked_out_branch)
	fi
	printf '%s\n' "$head"
}

# First ticket key in the branch name (OS-10505), otherwise the branch name without its remote, usable as a folder.
key_for() {
	ticket=$(printf '%s\n' "$1" | grep -oE '[A-Z][A-Z0-9]+-[0-9]+' | head -n 1)
	if [ -n "$ticket" ]; then
		printf '%s\n' "$ticket"
		return
	fi
	name=$1
	for remote in $(git remote); do
		case "$name" in
		"$remote"/*)
			name=${name#"$remote"/}
			break
			;;
		esac
	done
	printf '%s' "$name" | tr -c 'A-Za-z0-9._-' '-'
	printf '\n'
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
	run_dir="$repository_dir/$(key_for "$(reviewed_branch "${1:-}")")/$(date +%Y-%m-%d_%H%M%S)-$kind"
	mkdir -p "$run_dir"
	printf '%s/report.md\n' "$run_dir"
	;;
show)
	branch=$(checked_out_branch)
	latest=$(find "$repository_dir/$(key_for "$branch")" -mindepth 2 -maxdepth 2 -name report.md 2>/dev/null |
		sort | tail -n 1)
	if [ -z "$latest" ]; then
		echo "No review report found for $branch."
		exit 0
	fi
	echo "Report file: $latest"
	echo
	cat "$latest"
	;;
*)
	usage
	;;
esac
