#!/bin/sh
# Review scopes and report paths, used by /review, /review-deep and /fix-review.
# Layout: <documents>/reviews/<repository>/<ticket or branch>/<YYYY-MM-DD_HHMMSS>-<review|deep>/report.md
# <repository> is the main checkout's directory name, so worktrees of one repository share it. Each run folder records
# the reviewed branch in `branch`, so `show` keeps branches of the same ticket apart.
set -eu

usage() {
	echo "usage: review-report.sh scope [scope] | new <review|deep> [scope] | show" >&2
	exit 2
}

fail() {
	echo "$1" >&2
	exit 1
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

is_commit() {
	git rev-parse -q --verify "$1^{commit}" >/dev/null
}

# Resolves a review scope: nothing (uncommitted changes), `branch [<base>]`, an existing path (uncommitted changes in
# it), a ref, or a range. A path wins over a ref of the same name. Prints what the scope covers, the diff to read, and
# the changed files with paths from the repository root; untracked files are listed as `??`.
resolve_scope() {
	arg=${1:-}
	pathspec=
	untracked=yes
	case "$arg" in
	"")
		description="all uncommitted changes"
		rev=HEAD
		;;
	branch | "branch "*)
		base=${arg#branch}
		base=${base# }
		if [ -z "$base" ]; then
			base=$(default_base)
			[ "$base" != none ] ||
				fail "No default base branch (tried origin/HEAD, origin/main, origin/master, origin/develop); use \`branch <base>\`."
		fi
		is_commit "$base" || fail "Unknown base: $base"
		rev=$(git merge-base "$base" HEAD) || fail "No merge base between $base and HEAD."
		rev=$(git rev-parse --short "$rev")
		description="branch against $base (merge base $rev)"
		;;
	*)
		if [ -e "$arg" ]; then
			description="uncommitted changes in $arg"
			pathspec=$arg
			rev=HEAD
		else
			case "$arg" in
			*...*) left=${arg%%...*} right=${arg#*...} description="range $arg" ;;
			*..*) left=${arg%%..*} right=${arg#*..} description="range $arg" ;;
			*) left=$arg right= description="ref $arg against the working tree" ;;
			esac
			[ -n "$left$right" ] || fail "Not a path, ref, or range: $arg"
			for end in "$left" "$right"; do
				[ -z "$end" ] || is_commit "$end" || fail "Not a path, ref, or range: $arg"
			done
			rev=$arg
			untracked=no
		fi
		;;
	esac

	files=$(
		git diff --name-status "$rev" ${pathspec:+-- "$pathspec"}
		if [ "$untracked" = yes ]; then
			git ls-files --others --exclude-standard --full-name -- "${pathspec:-:/}" | awk '{ print "??\t" $0 }'
		fi
	)
	frontend=$(printf '%s\n' "$files" | awk -F '\t' 'NF { print $NF }' |
		grep -E '\.(tsx?|jsx?|css|scss|twig)$|(^|/)(app|components)/' || true)

	echo "Scope: $description"
	echo "Diff: git diff $rev${pathspec:+ -- $pathspec}"
	if [ "$untracked" = yes ]; then
		echo "Untracked files: included"
	else
		echo "Untracked files: not part of this scope"
	fi
	if [ -n "$files" ]; then
		printf 'Changed files:\n%s\n' "$files"
	else
		echo "Changed files: none"
	fi
	if [ -n "$frontend" ]; then
		printf 'Frontend files:\n%s\n' "$frontend"
	else
		echo "Frontend files: none"
	fi
}

case "${1:-}" in
scope)
	[ $# -le 2 ] || usage
	resolve_scope "${2:-}"
	;;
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
