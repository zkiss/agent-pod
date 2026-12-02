# Agent Pod

Run OpenCode in a disposable rootless Podman container. The checkout is writable, and OpenCode settings and sessions persist between runs.

## Quick start

On Linux, install Podman and verify `podman info` works without `sudo`. If your installation is missing `policy.json`, install your distribution's container policy configuration.

```sh
./agent-pod --workspace ~/src/my-project tui
./agent-pod --workspace ~/src/my-project run "Fix the failing tests"
./agent-pod --workspace ~/src/my-project sessions
./agent-pod --workspace ~/src/my-project tui --continue
```

In the TUI, use `/connect` to sign in and `/models` to select a model. Repeat `--env NAME=VALUE` before the command to set container environment variables, for example `--env "ANTHROPIC_API_KEY=$ANTHROPIC_API_KEY"`. Both `tui` and `run` auto-approve permission prompts and respect explicit denials.

By default the container path uses the checkout folder name: `~/src/my-project` opens at `/workspace/my-project`. If checkouts share a folder name and an OpenCode profile, give them distinct paths so `--continue` picks up the right session. The `sessions` list can also include other clones of the same Git project.

```sh
./agent-pod --workspace ~/src/my-project --workspace-path /workspace/project/repo tui
```

`--workspace-path project/repo` is shorthand for the same nested path.

## Profiles

Git, SSH, and OpenCode each use their own `default` profile. Select any of them independently:

```sh
./agent-pod --git-profile work --ssh-profile staging --opencode-profile coding tui
```

| Profile | What it stores | Default host location |
| --- | --- | --- |
| Git | Git config and HTTPS credentials | `~/.config/agent-pod/git/default/` |
| SSH | OpenSSH config and keys | `~/.config/agent-pod/ssh/default/` |
| SSH | `known_hosts` | `~/.local/state/agent-pod/ssh/default/` |
| OpenCode | Settings | `~/.config/agent-pod/opencode/default/` |
| OpenCode | Favorites and recent models | `~/.local/state/agent-pod/opencode/default/` |
| OpenCode | Sessions and provider logins (`opencode.db`) | `~/.local/share/agent-pod/opencode/default/` |

The launcher honors `XDG_CONFIG_HOME`, `XDG_STATE_HOME`, and `XDG_DATA_HOME`. Checkouts using the same OpenCode profile share its provider logins and database. Any agent running with that profile can access its data.

### Git and SSH

Git profiles are created on first use and mounted read/write. To configure one from inside the container:

```sh
./agent-pod --git-profile work shell
git config --global user.name "Your Name"
git config --global user.email "you@example.com"
```

If an HTTPS remote prompts for authentication, enter your username and use your provider token as the password. Git saves successful credentials in the profile's `credentials` file for later runs. The file stores tokens in plaintext and can hold entries for multiple hosts.

To set up SSH, run `./agent-pod shell` and generate a key in the writable profile:

```sh
ssh-keygen -t ed25519 -f /run/agent-pod/ssh/staging_ed25519
```

Register the public key with the destination, then reference the private key in `/run/agent-pod/ssh/config`:

```sshconfig
Host staging
    HostName staging.example.com
    User deploy
    IdentityFile /run/agent-pod/ssh/staging_ed25519
    IdentitiesOnly yes
```

Use the shell for the first connection to verify and accept the host key. One-shot Git runs reject unknown host keys. Use `--no-git-auth` or `--no-ssh-auth` to omit the respective credentials.

## Custom images

For more control, use `--image NAME` to run an image you built, loaded, or pulled into rootless Podman's local storage. The launcher uses it as-is. To keep OpenCode and the profile setup, extend the Agent Pod base:

```dockerfile
ARG AGENT_POD_BASE
FROM ${AGENT_POD_BASE}
USER root
RUN apk add --no-cache make
COPY --chmod=0755 my-tool /usr/local/bin/my-tool
USER agent
```

```sh
base=$(./agent-pod build)
podman build --build-arg "AGENT_POD_BASE=$base" -t localhost/my-agent:dev .agent
./agent-pod --image localhost/my-agent:dev tui
```

For a different distribution, supply the runtime setup shown in the base [Containerfile](Containerfile): OpenCode, Bash, the Agent Pod entrypoint, profile integration, and a writable home for UID/GID `1000`. Use `--rebuild` to refresh the launcher-managed base.

## Shared skills and agents

Put shared skills in `~/.config/agent-pod/skills/` and shared agent definitions in `~/.config/agent-pod/agents/`. Repeat `--skills-dir DIR` and `--agents-dir DIR` to add more read-only sources. OpenCode also discovers checkout-local definitions.

Run `./agent-pod --help` for all commands and options.
