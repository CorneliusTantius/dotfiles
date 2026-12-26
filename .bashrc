#
# ~/.bashrc
#

# If not running interactively, don't do anything
[[ $- != *i* ]] && return

# Case-insensitive tab completion and globbing
bind 'set completion-ignore-case on'
shopt -s nocaseglob

# ls: folders first and bright, files grey, details dim, leftovers dimmer; red only
# for broken links. Marks: / folder, * program, @ link.
export LS_COLORS='no=34:fi=37:di=1;97:ex=97:ln=34:or=31:mi=31:su=33:sg=33:ca=33:st=1;97:tw=1;97:ow=1;97:pi=34:so=34:do=34:bd=34:cd=34:*.log=90:*.lock=90:*.bak=90:*.tmp=90:*.swp=90:*~=90'
export TIME_STYLE=$'+%d %b  %Y\n%d %b %H:%M'
alias ls='ls --color=auto --classify=auto --group-directories-first'
alias la='ls -A'
alias ll='ls -lhgo'
alias lla='ll -A'
# cat with colours; plain text again as soon as it goes into a pipe or file.
# The real one is \cat. Debian calls bat "batcat".
for __bat in batcat bat; do command -v $__bat >/dev/null && alias cat="$__bat -pp"; done
export EDITOR=nano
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
