#!/bin/zsh

traverse() {
    # Depth is first argument, path is second argument
    # If depth is 0, we stop traversing and create symlinks
    # Otherwise, continue traversal and assume that nested folders are just ways to organize skills
    if [[ $1 -eq 0 ]]; then
        for dir in "$2"/*; do
            if [[ -d "$dir" ]]; then
                local link="$dotfiles_dir/agents/.agents/skills/$(basename "$dir")"
                if [[ -e "$link" || -L "$link" ]]; then
                    echo "Error: Skill link already exists: $link" >&2
                    return 1
                fi
                ln -s "$dir" "$link" || return 1
            fi
        done
    else
        for dir in "$2"/*; do
            if [[ -d "$dir" ]]; then
                traverse $(( $1 - 1 )) "$dir" || return 1
            fi
        done
    fi
}

usage() {
    echo "Usage: $0 <submodule> [depth]" >&2
    echo "  submodule  Submodule name, path, or directory name (e.g. ponytail)" >&2
    echo "  depth      Skill depth (default: 1)" >&2
}

if [[ $# -lt 1 || $# -gt 2 ]]; then
    usage
    exit 1
fi

submodule_input=$1
depth=${2:-1}
if [[ ! "$depth" =~ '^[0-9]+$' ]] || [[ $depth -lt 1 ]]; then
    echo "Error: Depth must be an integer greater than or equal to 1." >&2
    exit 1
fi
# Subtract 1 from depth to account for the skills directory in the repo
depth=$((depth - 1))

script_dir=$(cd "$(dirname "$0")" && pwd)
dotfiles_dir=$(git -C "$script_dir" rev-parse --show-toplevel 2>/dev/null)
if [[ -z "$dotfiles_dir" ]]; then
    echo "Error: Could not find the dotfiles Git repository." >&2
    exit 1
fi

input_path=${submodule_input%/}
if [[ "$input_path" == /* ]]; then
    input_path=${input_path:A}
    if [[ "$input_path" == "$dotfiles_dir/"* ]]; then
        input_path=${input_path#$dotfiles_dir/}
    fi
else
    input_path=${input_path#./}
fi

submodule_path=""
best_rank=99
ambiguous=0
for entry in "${(@f)$(git -C "$dotfiles_dir" config -f .gitmodules --get-regexp '^submodule\..*\.path$' 2>/dev/null)}"; do
    [[ -z "$entry" ]] && continue
    key=${entry%% *}
    candidate_path=${entry#* }
    name=${key#submodule.}
    name=${name%.path}
    url=$(git -C "$dotfiles_dir" config -f .gitmodules --get "submodule.$name.url" 2>/dev/null)

    rank=99
    if [[ "$input_path" == "$candidate_path" || "$input_path" == "$name" ]]; then
        rank=1
    elif [[ -n "$url" && "$input_path" == "$url" ]]; then
        rank=2
    elif [[ "$input_path" == "${candidate_path:t}" ]]; then
        rank=3
    elif [[ "$input_path" == */* && "$candidate_path" == */"$input_path" ]]; then
        rank=3
    fi

    if (( rank < best_rank )); then
        submodule_path=$candidate_path
        best_rank=$rank
        ambiguous=0
    elif (( rank == best_rank )) && [[ "$candidate_path" != "$submodule_path" ]]; then
        ambiguous=1
    fi
done

if (( ambiguous )); then
    echo "Error: Submodule '$submodule_input' is ambiguous." >&2
    exit 1
fi
if [[ -z "$submodule_path" ]]; then
    echo "Error: Submodule '$submodule_input' not found in .gitmodules." >&2
    exit 1
fi

submodule_abs="$dotfiles_dir/$submodule_path"
skills_dir="$submodule_abs/skills"
skills_link_dir="$dotfiles_dir/agents/.agents/skills"

echo "Updating submodule $submodule_path..."
if ! git -C "$dotfiles_dir" submodule update --init --remote -- "$submodule_path"; then
    echo "Error: Failed to update submodule: $submodule_path" >&2
    exit 1
fi

if [[ ! -d "$skills_dir" ]]; then
    echo "Error: No skills directory found in the submodule: $submodule_path" >&2
    exit 1
fi

mkdir -p "$skills_link_dir"
skills_dir=${skills_dir:A}

# Remove symlinks previously created for this submodule so removed/renamed skills disappear
for link in "$skills_link_dir"/*(N@); do
    target=$(readlink "$link")
    if [[ "$target" != /* ]]; then
        target="$skills_link_dir/$target"
    fi
    target=${target:A}
    if [[ "$target" == "$skills_dir/"* ]]; then
        rm -f "$link"
    fi
done

traverse $depth "$skills_dir"
