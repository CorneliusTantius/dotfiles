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
# With icons where eza is installed. "ls" with options of its own, or into a pipe,
# stays the real one, as eza reads some of them differently (-t, -h).
if command -v eza >/dev/null; then
    # Details dim, sizes mid grey, no colours by file type
    export EZA_COLORS='ur=90:uw=90:ux=90:ue=90:gr=90:gw=90:gx=90:tr=90:tw=90:tx=90:su=90:sf=90:xa=90:xx=90:sn=34:sb=34:da=90:im=37:vi=37:mu=37:lo=37:cr=37:do=37:co=37:bu=37:sc=37:tm=90:cm=90'
    unalias ls
    __eza() { eza --icons=auto --color=auto --classify=auto --group-directories-first "$@"; }
    # "function" matters: bash would put the alias above into "ls() {"
    function ls {
        local arg real=
        [ -t 1 ] || real=1
        for arg; do [[ $arg == -* ]] && real=1; done
        if [ "$real" ]; then command ls --color=auto --classify=auto --group-directories-first "$@"
        else __eza -1 "$@"; fi
    }
    alias la='__eza -1a'
    alias ll='__eza -l --no-user'
    alias lla='__eza -la --no-user'
fi
# cat with colours; plain text again as soon as it goes into a pipe or file.
# The real one is \cat. Debian calls bat "batcat".
for __bat in batcat bat; do command -v $__bat >/dev/null && alias cat="$__bat -pp"; done
export EDITOR=nano
alias grep='grep --color=auto'
# Matches lit like a search in man, file names grey (the standard red looks like an error)
export GREP_COLORS='ms=30;47:mc=30;47:sl=:cx=:fn=34:ln=90:bn=90:se=90'
# Man pages: headings and options bright, names mid grey, search hits lit.
# -c: groff's old output, the only one less can colour.
export MANPAGER='less -R --use-color -Dd+W -Du+b -DSkw -DPK' MANROFFOPT=-c

# History: long, without repeats, and shared by all terminals (saved after each
# command). Start a command with a space to keep it out.
HISTSIZE=50000 HISTFILESIZE=50000 HISTCONTROL=ignoreboth:erasedups
shopt -s histappend
# Ctrl+F (or Ctrl+R) searches it with fzf, which without this would also take Ctrl+T and Alt+C.
export FZF_DEFAULT_OPTS='--height=40% --layout=reverse --info=inline-right --color=16,fg:4,fg+:15,bg+:0,hl:15,hl+:15:bold,prompt:4,pointer:7,marker:7,info:8,spinner:8,header:8,separator:0,scrollbar:8,gutter:-1'
command -v fzf >/dev/null && FZF_CTRL_T_COMMAND= FZF_ALT_C_COMMAND= eval "$(fzf --bash 2>/dev/null)"
declare -F __fzf_history__ >/dev/null && bind -x '"\C-f": __fzf_history__'
alias ..='cd ..'

# Prompt: grey folder and git branch, then a silver › that is red when the last
# command failed. Over SSH the host comes first. One line each: install.sh
# compares this file with yours line by line.
__prompt() { [[ $? == 0 ]] && __mark=37 || __mark=31; __branch=$(git branch --show-current 2>/dev/null); }
PROMPT_COMMAND=__prompt
PROMPT_COMMAND+='; history -a'
[[ $TERM == linux ]] && __sign='>' || __sign='›'
PS1='${SSH_CONNECTION:+\h }\[\e[34m\]\W\[\e[90m\]${__branch:+ $__branch} \[\e[${__mark}m\]${__sign}\[\e[0m\] '

export PATH="$HOME/.local/bin:$PATH"

# Machine-specific additions (nvm, conda...); install.sh moves them here.
[[ -f ~/.bashrc.local ]] && . ~/.bashrc.local
