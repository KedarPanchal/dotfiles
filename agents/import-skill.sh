#!/bin/zsh

traverse() {
    # Depth is first argument, path is second argument
    # If depth is 0, we stop traversing and create symlinks
    # Otherwise, continue traversal and assume that nested folders are just ways to organize skills
    if [[ $1 -eq 0 ]]; then
        for dir in "$2"/*; do
            if [[ -d "$dir" ]]; then
                ln -s "$dir" "$dotfiles_dir/agents/.agents/skills/$(basename "$file")"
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

printf "Enter the git repository URL for the skill you want to import: "
read -r repo_url
if [[ -z "$repo_url" ]]; then
    echo "Error: Git repository URL cannot be empty."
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
if [[ ! -d "$dotfiles_dir/complex-skills" ]]; then
    mkdir -p "$dotfiles_dir/agents/complex-skills"
fi

git submodule add "$repo_url" "$dotfiles_dir/agents/complex-skills/$(basename "$repo_url" .git)"

# Check for existence of a skills directory in the cloned repo
if [[ ! -d "$dotfiles_dir/agents/complex-skills/$(basename "$repo_url" .git)/skills" ]]; then
    echo "Error: No skills directory found in the cloned repository."
    rm -rf "$dotfiles_dir/agents/complex-skills/$(basename "$repo_url" .git)"
    exit 1
fi

traverse $depth "$dotfiles_dir/agents/complex-skills/$(basename "$repo_url" .git)/skills"
