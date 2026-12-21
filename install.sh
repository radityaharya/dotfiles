#!/bin/bash

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

banner() {
  echo -e "${GREEN}
         ██████   ███  ████                  
      ███░░███ ░░░  ░░███                  
     ░███ ░░░  ████  ░███   ██████   █████ 
    ███████   ░░███  ░███  ███░░███ ███░░  
   ░░░███░     ░███  ░███ ░███████ ░░█████ 
     ░███      ░███  ░███ ░███░░░   ░░░░███
 ██  █████     █████ █████░░██████  ██████ 
░░  ░░░░░     ░░░░░ ░░░░░  ░░░░░░  ░░░░░░  
  ${NC}"
  echo -e "${YELLOW}
  https://github.com/radityaharya/dotfiles
  ${NC}"
}

countdown() {
  trap 'echo -e "\n${RED}Installation cancelled${NC}"; exit 130' INT
  echo -e "${YELLOW}Installation will begin in 5 seconds... Press Ctrl+C to cancel${NC}"

  local i
  for i in 5 4 3 2 1; do
    printf '\r  %s ' "$i"
    sleep 1
  done
  printf '\r    \r'
  trap - INT
}

setup_dotfiles() {
  local dotfiles_dir="$HOME/dotfiles"

  if [ ! -d "$dotfiles_dir" ]; then
    echo -e "${YELLOW}Cloning dotfiles repository...${NC}"
    git clone https://github.com/radityaharya/dotfiles "$dotfiles_dir"
    return
  fi

  cd "$dotfiles_dir"

  local branch
  branch=$(git symbolic-ref --short -q HEAD || true)
  if [ "$branch" != "main" ]; then
    echo -e "${YELLOW}Checkout is on '${branch:-detached HEAD}', not main; skipping update.${NC}"
    return
  fi

  echo -e "${YELLOW}Updating dotfiles repository...${NC}"
  if git pull --ff-only --autostash origin main; then
    echo -e "${GREEN}Dotfiles repository is up to date ($(git rev-parse --short HEAD)).${NC}"
  else
    echo -e "${YELLOW}Could not fast-forward (local commits or conflicts); continuing with the current checkout.${NC}"
  fi
}

# Run the freshly pulled installer instead of this (possibly outdated) copy; bash must not
# keep reading a script that git just rewrote, and `curl | bash` has no file to re-run.
reexec_latest() {
  local latest="$HOME/dotfiles/install.sh"
  [ -f "$latest" ] || return 0
  DOTFILES_UPDATED=1 exec bash "$latest" "$@"
}

ANSIBLE_CORE_MIN="2.19"

ansible_is_current() {
  command -v ansible &>/dev/null || return 1
  local current
  current=$(ansible --version | head -1 | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?' | head -1)
  [ "$(printf '%s\n%s\n' "$ANSIBLE_CORE_MIN" "$current" | sort -V | head -1)" = "$ANSIBLE_CORE_MIN" ]
}

install_ansible() {
  export PATH="$HOME/.local/bin:$PATH"

  if ! ansible_is_current; then
    echo -e "${YELLOW}Installing Ansible (core >= ${ANSIBLE_CORE_MIN}) via pipx...${NC}"
    if ! command -v pipx &>/dev/null; then
      sudo apt-get update
      sudo apt-get install -y pipx
    fi
    pipx install --force --include-deps ansible
    echo -e "${GREEN}Ansible installed successfully.${NC}"
  else
    echo -e "${GREEN}Ansible is already installed.${NC}"
    if command -v pipx &>/dev/null; then
      pipx upgrade --include-injected ansible 2>/dev/null || true
    fi
  fi

  echo -e "${YELLOW}Installing required Ansible collections...${NC}"
  ansible-galaxy collection install --upgrade -r "$(pwd)/ansible/requirements.yml"
  echo -e "${GREEN}Ansible collections installed successfully.${NC}"
}

run_ansible() {
  echo -e "${YELLOW}Running Ansible playbook...${NC}"
  cd "$HOME/dotfiles/ansible"
  ansible-playbook playbook.yml
}

main() {
  if [ -z "$DOTFILES_UPDATED" ]; then
    banner
    countdown

    if ! command -v git &>/dev/null; then
      echo -e "${YELLOW}Installing git...${NC}"
      sudo apt-get update && sudo apt-get install -y git
    fi

    if [ -z "$DOTFILES_TEST" ]; then
      setup_dotfiles
      reexec_latest "$@"
    else
      echo -e "${YELLOW}Skipping dotfiles setup...${NC}"
    fi
  fi

  cd "$HOME/dotfiles"
  install_ansible
  run_ansible

  echo -e "${GREEN}Installation complete!${NC}"
}

main "$@"
