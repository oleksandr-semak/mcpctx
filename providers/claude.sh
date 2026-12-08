# mcpctx provider: Claude Code. The provider contract is in mcpctx under "providers".

PROVIDER_BIN="${MCPCTX_CLAUDE:-claude}"
PROVIDER_BIN_VAR=MCPCTX_CLAUDE
PROVIDER_SESSION_FLAGS=" -c --continue -r --resume --session-id --fork-session --from-pr --teleport --no-session-persistence -h --help -v --version "

provider_cmd() {
  local a ask='[]' denied='[]' why="" hint="" settings=() strict=(--strict-mcp-config) session=()
  if ((${#askcfgs[@]})); then
    # Claude Code turns each UTF-16 unit outside A-Za-z0-9_- in a server name into _ in its tool names,
    # so a character above U+FFFF becomes __.
    ask=$(jq -cn '[inputs | .mcpServers | keys[] | "mcp__" + (explode | map(
        if (. >= 48 and . <= 57) or (. >= 65 and . <= 90) or (. >= 97 and . <= 122) or . == 45 or . == 95 then [.]
        elif . > 65535 then [95, 95] else [95] end) | add // [] | implode)]' "${askcfgs[@]}")
    why="the ask rules for ${asks[*]}" hint=", or mark the env safe in MCPCTX_SAFE_ENVS"
  fi
  if ((keep)); then
    strict=()
    if ((${#deny[@]})); then
      denied=$(printf '%s\n' "${deny[@]}" | jq -cRn '[inputs | {serverName: .}]')
      why+="${why:+ and }the --keep deny list" hint=""   # MCPCTX_SAFE_ENVS cannot remove the deny list
    fi
  fi
  if [[ -n "$why" ]]; then
    for a in "${extra[@]}"; do   # Claude Code docs do not say whether a second --settings merges or replaces
      [[ "$a" != --settings && "$a" != --settings=* ]] || die "--settings after -- clashes with $why; put those settings in ~/.claude/settings.json$hint"
    done
    jq -n --argjson ask "$ask" --argjson denied "$denied" '
      (if $ask == [] then {} else {permissions: {ask: $ask}} end)
      + (if $denied == [] then {} else {deniedMcpServers: $denied} end)' > "$1/settings.json"
    settings=(--settings "$1/settings.json")
  fi
  case "$3" in
    new) session=(--session-id "$2") ;;
    resume) session=(--resume "$2") ;;
  esac
  # --mcp-config takes every word after it, so it goes last.
  cmd=("$PROVIDER_BIN" "${extra[@]}" "${settings[@]}" "${strict[@]}" "${session[@]}" --mcp-config "${cfgs[@]}")
}
