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

commit_id() {
	git rev-parse -q --verify --end-of-options "$1^{commit}"
}

# Like git rev-parse --sq-quote, include the leading space. Keep simple arguments readable.
shell_arg() {
	case "$1" in
	*[!a-zA-Z0-9_./-]*) git rev-parse --sq-quote "$1" ;;
	*) printf ' %s' "$1" ;;
	esac
}

# Freeze both ends of a committed review. A...B starts at the merge base; A..B starts at A.
resolve_range() {
	case "$arg" in
	*...*) left=${arg%%...*} right=${arg#*...} ;;
	*) left=${arg%%..*} right=${arg#*..} ;;
	esac
	[ -n "$left$right" ] || fail "Not a path, ref, or range: $arg"
	diff_base=$(commit_id "${left:-HEAD}") || fail "Not a path, ref, or range: $arg"
	review_head=$(commit_id "${right:-HEAD}") || fail "Not a path, ref, or range: $arg"
	case "$arg" in
	*...*) diff_base=$(git merge-base "$diff_base" "$review_head") || fail "No merge base for $arg." ;;
	esac
	rev=$diff_base..$review_head
	description="range $arg"
	context="commit $review_head"

	# File named branches under their own name, even when two branches point at the same commit.
	ref=$(git rev-parse --verify --symbolic-full-name --end-of-options "${right:-HEAD}")
	case "$ref" in
	refs/heads/*) review_branch=${ref#refs/heads/} ;;
	refs/remotes/*) review_branch=${ref#refs/remotes/*/} ;;
	*) [ "$review_head" = "$checkout_head" ] || review_branch=$right ;;
	esac
}

# Resolve the target the same way for the review and its report folder. An existing path wins over a ref.
resolve_scope() {
	arg=${1:-}
	checkout_branch=$(checked_out_branch)
	checkout_head=$(commit_id HEAD)
	review_branch=$checkout_branch
	review_head=$checkout_head
	diff_base=$checkout_head
	context="working tree"
	rev=HEAD
	pathspec=
	untracked=yes
	case "$arg" in
	"")
		description="all uncommitted changes"
		;;
	branch | "branch "*)
		base=${arg#branch}
		base=${base# }
		if [ -z "$base" ]; then
			base=$(default_base)
			[ "$base" != none ] ||
				fail "No default base branch (tried origin/HEAD, origin/main, origin/master, origin/develop); use \`branch <base>\`."
		fi
		base_id=$(commit_id "$base") || fail "Unknown base: $base"
		diff_base=$(git merge-base "$base_id" "$checkout_head") || fail "No merge base between $base and HEAD."
		rev=$(git rev-parse --short "$diff_base")
		description="branch against $base (merge base $rev)"
		;;
	*)
		if [ -e "$arg" ]; then
			description="uncommitted changes in $arg"
			# Shell quoting alone doesn't stop Git matching items[1].txt against items1.txt.
			case "$arg" in
			:*|*'*'*|*'?'*|*'['*|*'\'*) pathspec=":(literal)$arg" ;;
			*) pathspec=$arg ;;
			esac
		else
			untracked=no
			case "$arg" in
			*..*) resolve_range ;;
			*)
				diff_base=$(commit_id "$arg") || fail "Not a path, ref, or range: $arg"
				description="ref $arg against the working tree"
				rev=$arg
				;;
			esac
		fi
		;;
	esac
}

print_scope() {
	files=$(
		git diff --name-status "$rev" -- ${pathspec:+"$pathspec"}
		if [ "$untracked" = yes ]; then
			git ls-files --others --exclude-standard --full-name -- "${pathspec:-:/}" | awk '{ print "??\t" $0 }'
		fi
	)
	frontend=$(printf '%s\n' "$files" | awk -F '\t' 'NF { print $NF }' |
		grep -E '\.(tsx?|jsx?|css|scss|twig)$|(^|/)(app|components)/' || true)

	printf 'Scope: %s\n' "$description"
	printf 'Checkout branch: %s @ %s\n' "$checkout_branch" "$checkout_head"
	printf 'Reviewed branch: %s\nReviewed HEAD: %s\n' "$review_branch" "$review_head"
	printf 'Diff base: %s\nContext: %s\n' "$diff_base" "$context"
	printf 'Diff: git diff%s%s\n' "$(shell_arg "$rev")" "${pathspec:+ --$(shell_arg "$pathspec")}"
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
	print_scope
	;;
new)
	[ $# -ge 2 ] || usage
	kind=$2
	case "$kind" in
	review | deep) ;;
	*) usage ;;
	esac
	shift 2
	resolve_scope "${1:-}"
	run_dir="$repository_dir/$(key_for "$review_branch")/$(date +%Y-%m-%d_%H%M%S)-$kind"
	mkdir -p "$run_dir"
	printf '%s\n' "$review_branch" >"$run_dir/branch"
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
