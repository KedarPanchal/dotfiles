#!/bin/zsh

traverse() {
    # Depth is first argument, path is second argument
    # If depth is 0, we stop traversing and create symlinks
    # Otherwise, continue traversal and assume that nested folders are just ways to organize skills
    if [[ $1 -eq 0 ]]; then
        for dir in "$2"/*; do
            if [[ -d "$dir" ]]; then
                ln -s "$dir" "$dotfiles_dir/agents/.agents/skills/$(basename "$dir")"
            fi
        done
    else
        for dir in "$2"/*; do
            if [[ -d "$dir" ]]; then
                traverse $(( $1 - 1 )) "$dir"
            fi
        done
    fi
}

printf "Enter the path to your dotfiles directory (default: $HOME/.dotfiles): "
IFS= read -r dotfiles_dir
dotfiles_dir=${dotfiles_dir:-"$HOME/.dotfiles"}

if [[ ! -d "$dotfiles_dir" ]]; then
    echo "Error: Dotfiles directory does not exist: $dotfiles_dir"
    exit 1
fi
dotfiles_dir=$(cd "$dotfiles_dir" && pwd)

if ! git -C "$dotfiles_dir" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "Error: Dotfiles directory is not a Git repository: $dotfiles_dir"
    exit 1
fi

printf "Enter the git repository URL for the skill you want to import: "
read -r repo_url
if [[ -z "$repo_url" ]]; then
    echo "Error: Git repository URL cannot be empty."
    exit 1
fi
repo_url=${repo_url%/}
repo_name=${repo_url##*/}
repo_name=${repo_name%.git}
if [[ -z "$repo_name" ]]; then
    echo "Error: Could not determine repository name from URL."
    exit 1
fi

printf "Enter the depth of the skill (default: 1): "
read -r depth
depth=${depth:-1}
if [[ $depth -lt 1 ]]; then
    echo "Error: Depth must be greater than or equal to 1."
    exit 1
fi
# Subtract 1 from depth to account for the skills directory in the repo
depth=$((depth - 1))

# Create complex-skills dir if it doesn't exist
mkdir -p "$dotfiles_dir/agents/complex-skills"
mkdir -p "$dotfiles_dir/agents/.agents/skills"

submodule_path="agents/complex-skills/$repo_name"
skills_dir="$dotfiles_dir/$submodule_path/skills"

# Clean up leftovers from a previous failed attempt so retrying works
if [[ ! -e "$dotfiles_dir/$submodule_path" ]] && ! git -C "$dotfiles_dir" ls-files --error-unmatch -- "$submodule_path" >/dev/null 2>&1; then
    git -C "$dotfiles_dir" config --remove-section "submodule.$submodule_path" >/dev/null 2>&1 || true
    rm -rf "$dotfiles_dir/.git/modules/$submodule_path"
fi

if [[ -e "$dotfiles_dir/$submodule_path" ]]; then
    echo "Error: Submodule path already exists: $submodule_path"
    exit 1
fi

if ! git -C "$dotfiles_dir" submodule add "$repo_url" "$submodule_path"; then
    echo "Error: Failed to add git submodule."
    exit 1
fi

# Check for existence of a skills directory in the cloned repo
if [[ ! -d "$skills_dir" ]]; then
    echo "Error: No skills directory found in the cloned repository."
    git -C "$dotfiles_dir" submodule deinit -f -- "$submodule_path" >/dev/null 2>&1 || true
    git -C "$dotfiles_dir" rm -f -- "$submodule_path" >/dev/null 2>&1 || true
    git -C "$dotfiles_dir" config --remove-section "submodule.$submodule_path" >/dev/null 2>&1 || true
    rm -rf "$dotfiles_dir/.git/modules/$submodule_path"
    exit 1
fi

traverse $depth "$skills_dir"
