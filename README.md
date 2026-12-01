# Agent Pod

Run OpenCode in a disposable rootless Podman container. Your checkout is writable at `/workspace`, and OpenCode sessions survive container removal.

## Quick start

Use a regular Linux user with rootless Podman. Check `podman info` before running the launcher; the host also needs Bash and GNU coreutils.

If the first image build reports `no policy.json file found`, your Podman installation is missing its container image policy. Install the policy configuration provided by your distribution or configure a per-user policy at `${XDG_CONFIG_HOME:-$HOME/.config}/containers/policy.json` that permits the pinned OpenCode image.

```sh
./agent-pod --workspace ~/src/my-project tui
```

The first launch builds the base image from the pinned official OpenCode V2 image and installs Bash, Git, and OpenSSH. In the TUI, use `/connect` to sign in to your model provider, then `/models` to select a model. For a provider with a device flow, open the authorization URL in your host browser. To use a key already exported on the host, add a launcher option such as `--pass-env ANTHROPIC_API_KEY`.

```sh
./agent-pod --workspace ~/src/my-project run "Fix the failing tests"
./agent-pod --workspace ~/src/my-project sessions
./agent-pod --workspace ~/src/my-project tui --continue
./agent-pod --workspace ~/src/my-project tui --session ses_...
```

`tui` and `run` use OpenCode's private server and `--auto`, which approves permission prompts while respecting explicit denials. `run` does not allocate a TTY; use `run --format json "..."` for machine-readable output. Put launcher options before the command and OpenCode options after it.

## Project tools

Create a file in your checkout such as `agent-packages.txt`:

```text
# Alpine package names, one per line
nodejs
npm
python3
make
```

```sh
./agent-pod --workspace ~/src/my-project --packages agent-packages.txt tui
./agent-pod --workspace ~/src/my-project --packages agent-packages.txt run "Run the tests"
./agent-pod --workspace ~/src/my-project --packages agent-packages.txt --rebuild build
```

The launcher reuses a derived image for the same base and package list. Use `--rebuild` to refresh it. If you omit `--packages`, `--rebuild` refreshes the base instead. Image builds receive neither the checkout nor runtime credentials. Use your project's normal dependency commands for libraries; workspace files like `node_modules` persist with the checkout.

## Git profiles

The launcher automatically uses the `default` Git profile when present. Leave it absent if you only need local Git or anonymous remotes. Select another profile with `--git-auth work`, or skip the Git config and HTTPS credentials for a run with `--no-git-auth`.

```text
~/.config/agent-pod/git/default/
  config            # optional Git settings, including user.name and user.email
  credentials       # optional HTTPS credentials
```

To let the agent make commits, set an identity in the profile's `config`. Your normal host Git configuration is outside the container.

```gitconfig
[user]
    name = Your Name
    email = you@example.com
```

### HTTPS

The `credentials` file uses [Git's credential-store format](https://git-scm.com/docs/git-credential-store#_storage_format): one URL per line, such as `https://USERNAME:TOKEN@github.com`. Use the username and token type required by the provider. A single file can contain credentials for both `github.com` and `bitbucket.org` and Git matches them to HTTPS remotes.

To add an entry without putting the token in your shell history, run this in Bash:

```bash
profile="${XDG_CONFIG_HOME:-$HOME/.config}/agent-pod/git/default"
mkdir -p -m 700 "$profile"
(
  umask 077
  read -rsp 'Git token: ' token && {
    printf '\n' >&2
    printf 'protocol=https\nhost=%s\nusername=%s\npassword=%s\n\n' \
      github.com YOUR_GITHUB_USERNAME "$token" |
      git credential-store --file "$profile/credentials" store
  }
)
chmod 600 "$profile/credentials"
```

Repeat with the appropriate host and username to add a second provider. For repo-specific credentials on the same host, set `credential.useHttpPath = true` using `[credential]` in the profile's Git `config` and include a `path=OWNER/REPO.git` field when storing each entry.

## SSH

Put SSH config and keys in `~/.config/agent-pod/ssh/default/`. The launcher mounts that directory read-only and loads its `config` through OpenSSH's system config, so `ssh`, `scp`, `sftp`, Git, and other tools that invoke OpenSSH can use the same settings. Choose another profile with `--ssh-profile NAME`. Without that flag, the SSH profile follows the Git profile name, or uses `default`. Keys in the original `git/<profile>/ssh/` location still work when there is no matching `ssh/<profile>/` directory.

Copy a dedicated private key into the profile with mode `0600` and register its public key with the destination. Set `IdentityFile` to the key's **container path** in the profile's `config`:

```sshconfig
Host staging
    HostName staging.example.com
    User deploy
    IdentityFile /run/agent-pod/ssh/staging_ed25519
    IdentitiesOnly yes
```

Open `./agent-pod --workspace ~/src/my-project shell` and run `ssh staging` or `scp ./file staging:/tmp/`. For Git, configure the Git host the same way and use an SSH remote such as `git@github.com:OWNER/REPO.git`. For different keys on the same host, use distinct SSH aliases.

On the first connection, verify the host key fingerprint before accepting it. OpenSSH writes the key to that profile's writable `known_hosts`, which is shared across commands and container runs. One-shot Git runs use strict, noninteractive SSH; for other commands you can set `BatchMode yes` and `StrictHostKeyChecking yes` in their SSH host entries if desired.

To use an unlocked SSH agent, add `--ssh-agent` before the command. The forwarded socket lets the container request signatures from that agent. Use `--no-ssh-auth` to omit SSH keys, settings, and agent forwarding while retaining writable host-key state. Combine it with `--no-git-auth` to omit both credential sources.

## Skills, agents, and storage

Put shared skills in `~/.config/agent-pod/skills/<name>/SKILL.md` and OpenCode agent definitions in `~/.config/agent-pod/agents/<name>.md`. For a custom subagent, set `mode: subagent` in its frontmatter. Use `--skills-dir` or `--agents-dir` to mount a different directory. OpenCode also discovers the checkout's own `.opencode/` definitions and `AGENTS.md` as usual.

| Files | Default location |
| --- | --- |
| Git profiles, SSH profiles, shared skills, and shared agent definitions | `~/.config/agent-pod/` |
| OpenCode sessions and saved model logins | `~/.local/share/agent-pod/projects/<checkout-id>/opencode/` |
| Writable SSH `known_hosts` | `~/.local/state/agent-pod/ssh/<profile>/known_hosts` |
| Built images | Rootless Podman storage (`podman images`) |

The launcher respects `XDG_CONFIG_HOME`, `XDG_DATA_HOME`, and `XDG_STATE_HOME`. Session directories are keyed by the checkout's canonical path. Use `--state-dir DIR` on every launch to select an explicit location, for example after moving a checkout. Back up that directory to retain history, and treat the backup as sensitive: OpenCode saves provider credentials in the database alongside sessions. Ongoing processes stop with the container.

## What the container can access

The agent can write to the checkout (including `.git`), session data, and SSH host-key state for the selected profile. It can read any mounted keys and HTTPS tokens, even though those mounts are read-only. Use a dedicated clone if you want to keep your everyday checkout outside that boundary, and give each profile only the credentials you want its sessions to use. Normal outbound networking is available; the launcher publishes no ports.
