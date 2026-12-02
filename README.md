# claude-profiles

Run [Claude Code](https://claude.com/claude-code) under more than one account, at the same time, with a flag:

```sh
claude --profile personal     # one account
claude --profile work         # another, in a second terminal
claude --profile              # list profiles
```

A profile is just a Claude Code config directory (`~/.claude-<name>`), selected through `CLAUDE_CONFIG_DIR`. Each one has its own login, settings, memory and history, so two sessions never share an account.

This is the approach the Claude Code team [recommends for multiple accounts](https://github.com/anthropics/claude-code/issues/27359) (one config directory per account, see the [env vars docs](https://code.claude.com/docs/en/env-vars)). There is no built-in `--profile` flag; this script adds one, plus a profile list, typo suggestions and `CLAUDE_PROFILE` for your status line.

Unknown names don't fail blindly:

```
$ claude --profile perosnal
Unknown profile 'perosnal'. Did you mean 'personal'? [Y]es / [c]reate 'perosnal' / [n]o:

$ claude --profile client-x
Profile 'client-x' does not exist. Create it? [y/N]:
```

Creating a profile makes the directory; run `/login` the first time you start it. Outside a terminal (scripts, CI) an unknown name is an error, never a prompt.

## Install

It is one POSIX `sh` file with no dependencies.

```sh
mkdir -p ~/.local/bin
curl -fsSL https://raw.githubusercontent.com/codentide/claude-profiles/main/claude-profiles \
  -o ~/.local/bin/claude-profiles && chmod 755 ~/.local/bin/claude-profiles
```

Or from a clone: `install -m 755 claude-profiles ~/.local/bin/claude-profiles`.

To get the `claude --profile` spelling, make it come first in `PATH` under the name `claude`:

```sh
mkdir -p ~/bin-shims && ln -s ~/.local/bin/claude-profiles ~/bin-shims/claude
# in ~/.zprofile or ~/.bash_profile:  export PATH="$HOME/bin-shims:$PATH"
```

The script finds the real `claude` further down `PATH` and skips itself. If you already have another wrapper in front of it, set `CLAUDE_PROFILES_BIN` to the real binary to avoid a loop.

## Configuration

| Variable | Default | Meaning |
| --- | --- | --- |
| `CLAUDE_PROFILES_DEFAULT` | `default` | Name of the profile that is the stock `~/.claude` |
| `CLAUDE_PROFILES_HOME` | `$HOME` | Where profile directories live |
| `CLAUDE_PROFILES_BIN` | first `claude` in `PATH` that is not this script | The real binary |

`claude` is started with `CLAUDE_PROFILE=<name>` in its environment, so a status line can show which account is active:

```sh
[ -n "$CLAUDE_PROFILE" ] && printf '[%s] ' "$CLAUDE_PROFILE"
```

## Behavior worth knowing

- Without `--profile`, nothing changes: your environment is passed through untouched.
- The default profile unsets `CLAUDE_CONFIG_DIR` instead of pointing it at `~/.claude`. On macOS the login is reportedly kept in the Keychain under a name derived from that variable (not verified here), so setting it could ask you to log in again.
- Parsing stops at `--`, and `--profile` inside a quoted prompt is left alone.
- On macOS, a profile's login lives in the Keychain, not in the directory. That worked in the author's tests; it has not been checked on every Claude Code version.
- This is not an official Anthropic feature. Keep each account's use within its own terms.

## Tests

```sh
sh test/run.sh && bash test/run.sh && dash test/run.sh
```

They run against a fake `claude` in a throwaway `HOME`.

## License

MIT. See [LICENSE](LICENSE).
