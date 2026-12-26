#
# ~/.bashrc
#

# If not running interactively, don't do anything
[[ $- != *i* ]] && return

# Case-insensitive tab completion and globbing
bind 'set completion-ignore-case on'
shopt -s nocaseglob

alias ls='ls --color=auto'
alias grep='grep --color=auto'
alias ..='cd ..'

# Prompt: grey folder and git branch, then a silver › that is red when the last
# command failed. Over SSH the host comes first. One line each: install.sh
# compares this file with yours line by line.
__prompt() { [[ $? == 0 ]] && __mark=37 || __mark=31; __branch=$(git branch --show-current 2>/dev/null); }
PROMPT_COMMAND=__prompt
[[ $TERM == linux ]] && __sign='>' || __sign='›'
PS1='${SSH_CONNECTION:+\h }\[\e[34m\]\W\[\e[90m\]${__branch:+ $__branch} \[\e[${__mark}m\]${__sign}\[\e[0m\] '

export PATH="$HOME/.local/bin:$PATH"

# Machine-specific additions (nvm, conda...); install.sh moves them here.
[[ -f ~/.bashrc.local ]] && . ~/.bashrc.local
