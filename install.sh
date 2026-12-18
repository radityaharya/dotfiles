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
  echo -e "${YELLOW}Installation will begin in 5 seconds...${NC}"
  echo -e "${YELLOW}Press Ctrl+C to cancel${NC}"

  if [ -t 0 ]; then
    for i in {5..1}; do
      echo -ne "\r$i "
      read -t 1 -n 1 key 2>/dev/null || true
      if [ $? -eq 0 ]; then
        echo -e "\n${RED}Installation cancelled${NC}"
        exit 1
      fi
    done
  else
    for i in {5..1}; do
      echo -ne "\r$i "
      sleep 1
    done
  fi
  echo
}

setup_dotfiles() {
  local dotfiles_dir="$HOME/dotfiles"

  if [ ! -d "$dotfiles_dir" ]; then
    echo -e "${YELLOW}Cloning dotfiles repository...${NC}"
    git clone https://github.com/radityaharya/dotfiles "$dotfiles_dir"
  fi

  cd "$dotfiles_dir"

  if [[ -n "$(git status --porcelain)" ]]; then
    git stash --include-untracked
  fi
  git pull origin main

  echo -e "${GREEN}Dotfiles repository is ready.${NC}"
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
  banner
  countdown

  if ! command -v git &>/dev/null; then
    echo -e "${YELLOW}Installing git...${NC}"
    sudo apt-get update && sudo apt-get install -y git
  fi

  if [ -z "$DOTFILES_TEST" ]; then
    setup_dotfiles
  else
    echo -e "${YELLOW}Skipping dotfiles setup...${NC}"
  fi

  install_ansible
  run_ansible

  echo -e "${GREEN}Installation complete!${NC}"
}

main
