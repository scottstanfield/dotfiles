# Swap vcs for comb_git in the left prompt elements.
POWERLEVEL9K_LEFT_PROMPT_ELEMENTS=(${POWERLEVEL9K_LEFT_PROMPT_ELEMENTS[@]/vcs/comb_git})

# Colours matching the default vcs segment config
typeset -g POWERLEVEL9K_COMB_GIT_CLEAN_FOREGROUND=76
typeset -g POWERLEVEL9K_COMB_GIT_MODIFIED_FOREGROUND=178
typeset -g POWERLEVEL9K_COMB_GIT_UNTRACKED_FOREGROUND=76
typeset -g POWERLEVEL9K_COMB_GIT_VISUAL_IDENTIFIER_EXPANSION=
typeset -g POWERLEVEL9K_COMB_GIT_LOADING_VISUAL_IDENTIFIER_COLOR=244

function prompt_comb_git() {
  local cwd=${(%):-%/}
  local output
  output=$(comb g.s git "$cwd" 2>/dev/null) || return
  [[ -z "$output" ]] && return

  # Parse the key='value' lines of -f sh into an associative array
  local -A g
  local line
  for line in ${(f)output}; do
    local key=${line%%=*}
    local val=${(Q)${line#*=}}
    g[$key]=$val
  done

  [[ -z ${g[branch]} ]] && [[ -z ${g[commit]} ]] && return

  # Determine state for foreground colour
  local state=CLEAN
  if (( ${g[unstaged]:-0} || ${g[conflicted]:-0} || ${g[staged]:-0} )); then
    state=MODIFIED
  elif (( ${g[untracked]:-0} )); then
    state=UNTRACKED
  fi

  # Build display string matching p10k's default git formatting
  local meta='%f'
  local clean='%76F'
  local modified='%178F'
  local untracked='%39F'
  local conflicted='%196F'

  local res

  # Branch name (truncate if > 32 chars)
  if [[ -n ${g[branch]} ]]; then
    local branch=${g[branch]}
    (( $#branch > 32 )) && branch="${branch[1,12]}…${branch[-12,-1]}"
    res+="${clean}${branch//\%/%%}"
  elif [[ -n ${g[tag]} && ${g[tag]} != "null" ]]; then
    local tag=${g[tag]}
    (( $#tag > 32 )) && tag="${tag[1,12]}…${tag[-12,-1]}"
    res+="${meta}#${clean}${tag//\%/%%}"
  elif [[ -n ${g[commit]} ]]; then
    res+="${meta}@${clean}${g[commit][1,8]}"
  fi

  # Upstream tracking branch (only if different from local)
  if [[ -n ${g[upstream]} && ${g[upstream]} != "null" ]]; then
    local remote_branch=${g[upstream]#*/}
    if [[ -n ${remote_branch} && ${remote_branch} != ${g[branch]} ]]; then
      res+="${meta}:${clean}${remote_branch//\%/%%}"
    fi
  fi

  # Ahead/behind
  if (( ${g[ahead]:-0} || ${g[behind]:-0} )); then
    (( ${g[behind]:-0} )) && res+=" ${clean}⇣${g[behind]}"
    (( ${g[ahead]:-0} && !${g[behind]:-0} )) && res+=" "
    (( ${g[ahead]:-0} )) && res+="${clean}⇡${g[ahead]}"
  fi

  # Stashes
  (( ${g[stash]:-0} )) && res+=" ${clean}*${g[stash]}"
  # Merge/rebase state
  [[ ${g[state]} != "clean" && -n ${g[state]} ]] && res+=" ${conflicted}${g[state]}"
  # Conflicted
  (( ${g[conflicted]:-0} )) && res+=" ${conflicted}~${g[conflicted]}"
  # Staged
  (( ${g[staged]:-0} )) && res+=" ${modified}+${g[staged]}"
  # Unstaged
  (( ${g[unstaged]:-0} )) && res+=" ${modified}!${g[unstaged]}"
  # Untracked
  (( ${g[untracked]:-0} )) && res+=" ${untracked}?${g[untracked]}"

  p10k segment -s $state -t "$res"
}
