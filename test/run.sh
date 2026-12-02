#!/bin/sh
# Usage: sh test/run.sh   (also run it with bash and dash)
# Runs claude-profiles against a fake claude inside a throwaway HOME.

HERE=$(cd "$(dirname "$0")/.." && pwd -P)
SCRIPT=$HERE/claude-profiles
pass=0
fail=0

new_env() {
  T=$(mktemp -d)
  mkdir -p "$T/home/.claude-personal" "$T/bin"
  # Fake claude: prints what the real one would receive.
  cat > "$T/bin/claude" <<'FAKE'
#!/bin/sh
echo "dir=${CLAUDE_CONFIG_DIR:-unset} profile=${CLAUDE_PROFILE:-unset}"
for a in "$@"; do echo "arg:$a"; done
FAKE
  chmod +x "$T/bin/claude"
  export HOME=$T/home PATH=$T/bin:/usr/bin:/bin
  unset CLAUDE_CONFIG_DIR CLAUDE_PROFILE CLAUDE_PROFILES_HOME CLAUDE_PROFILES_DEFAULT \
        CLAUDE_PROFILES_BIN CLAUDE_PROFILES_FORCE_INTERACTIVE
}

# check <name> <expected-substring> <actual>
check() {
  case $3 in
    *"$2"*) pass=$((pass + 1)) ;;
    *) fail=$((fail + 1)); printf 'FAIL %s\n  want: %s\n  got:  %s\n' "$1" "$2" "$3" ;;
  esac
}
# refute <name> <forbidden-substring> <actual>
refute() {
  case $3 in
    *"$2"*) fail=$((fail + 1)); printf 'FAIL %s\n  must not contain: %s\n  got: %s\n' "$1" "$2" "$3" ;;
    *) pass=$((pass + 1)) ;;
  esac
}

new_env
out=$("$SCRIPT" -p "hello world" 2>&1)
check "no flag: default profile, args intact" "dir=unset profile=default" "$out"
check "no flag: spaces preserved" "arg:hello world" "$out"

out=$(CLAUDE_CONFIG_DIR=/custom "$SCRIPT" --resume 2>&1)
check "no flag: external CLAUDE_CONFIG_DIR untouched" "dir=/custom profile=unset" "$out"

out=$(CLAUDE_CONFIG_DIR=/stale CLAUDE_PROFILES_DEFAULT=work "$SCRIPT" --profile work 2>&1)
check "default name unsets stale CLAUDE_CONFIG_DIR" "dir=unset profile=work" "$out"

out=$("$SCRIPT" --profile personal -p hi 2>&1)
check "existing profile sets dir" "dir=$HOME/.claude-personal profile=personal" "$out"
check "flag and value are stripped" "arg:-p" "$out"
refute "flag not forwarded" "--profile" "$out"

out=$("$SCRIPT" --profile=personal --resume 2>&1)
check "--profile=name form" "dir=$HOME/.claude-personal" "$out"

out=$("$SCRIPT" -p "use --profile x" 2>&1)
check "flag inside a prompt untouched" "arg:use --profile x" "$out"

out=$("$SCRIPT" -- --profile personal 2>&1)
check "stops parsing at --" "arg:--profile" "$out"
check "stops parsing at -- (no switch)" "profile=default" "$out"

out=$("$SCRIPT" --profile 2>&1); code=$?
check "bare --profile lists" "  personal" "$out"
check "bare --profile exits 0" "0" "$code"
refute "bare --profile does not start claude" "arg:" "$out"

out=$("$SCRIPT" --profile -p 2>&1); code=$?
check "--profile followed by a flag errors" "needs a name" "$out"
check "--profile followed by a flag exits 2" "2" "$code"

out=$("$SCRIPT" --profile nope 2>&1); code=$?
check "unknown non-interactive errors" "unknown profile 'nope'" "$out"
check "unknown non-interactive exits 2" "2" "$code"
[ ! -d "$HOME/.claude-nope" ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL non-interactive must not create"; }

out=$("$SCRIPT" --profile 'Bad/Name' 2>&1); code=$?
check "invalid name rejected" "invalid profile name" "$out"

out=$(printf 'y\n' | CLAUDE_PROFILES_FORCE_INTERACTIVE=1 "$SCRIPT" --profile fresh 2>&1)
check "interactive create: dir created" "created profile fresh" "$out"
check "interactive create: claude started on it" "dir=$HOME/.claude-fresh profile=fresh" "$out"

out=$(printf 'n\n' | CLAUDE_PROFILES_FORCE_INTERACTIVE=1 "$SCRIPT" --profile other 2>&1); code=$?
check "interactive decline exits 1" "1" "$code"
[ ! -d "$HOME/.claude-other" ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL decline must not create"; }

out=$(printf 'y\n' | CLAUDE_PROFILES_FORCE_INTERACTIVE=1 "$SCRIPT" --profile perosnal 2>&1)
check "typo: suggests closest" "Did you mean 'personal'" "$out"
check "typo: accepting uses the suggestion" "dir=$HOME/.claude-personal profile=personal" "$out"

out=$(printf 'c\n' | CLAUDE_PROFILES_FORCE_INTERACTIVE=1 "$SCRIPT" --profile perosnal 2>&1)
check "typo: c creates the typed name" "dir=$HOME/.claude-perosnal" "$out"

new_env
ln -s "$SCRIPT" "$T/bin/claude-self"
mkdir "$T/shim"
ln -s "$SCRIPT" "$T/shim/claude"
out=$(PATH=$T/shim:$PATH "$T/shim/claude" --profile personal 2>&1)
check "symlinked as claude: skips itself, finds the real one" "profile=personal" "$out"

new_env
out=$(PATH=/usr/bin:/bin "$SCRIPT" 2>&1); code=$?
check "no claude binary: exit 127" "127" "$code"

new_env
out=$(CLAUDE_PROFILES_BIN=$T/bin/claude PATH=/usr/bin:/bin "$SCRIPT" hi 2>&1)
check "CLAUDE_PROFILES_BIN wins over PATH" "arg:hi" "$out"

printf '%s passed, %s failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
