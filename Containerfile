FROM ghcr.io/anomalyco/opencode:2.4.3@sha256:e16d98088cf804b7a8f363458b668e9a2c9b9f2a5916750e92fe597b5fda8c01

USER root
COPY git-credential-agent-pod /usr/local/bin/git-credential-agent-pod
RUN apk add --no-cache bash ca-certificates git openssh-client \
    && chmod 0755 /usr/local/bin/git-credential-agent-pod \
    && { printf '%s\n' \
        'UserKnownHostsFile /run/agent-pod/ssh-state/known_hosts' \
        'Include /run/agent-pod/ssh/config'; \
        cat /etc/ssh/ssh_config; } > /etc/ssh/ssh_config.agent-pod \
    && mv /etc/ssh/ssh_config.agent-pod /etc/ssh/ssh_config \
    && addgroup -g 1000 agent \
    && adduser -D -u 1000 -G agent -s /bin/bash agent \
    && mkdir -p /home/agent/.config/opencode /home/agent/.local/share/opencode \
        /home/agent/.local/state /home/agent/.cache \
    && chown -R agent:agent /home/agent

ENV HOME=/home/agent
USER agent
WORKDIR /workspace
ENTRYPOINT ["opencode"]
