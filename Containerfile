FROM ghcr.io/anomalyco/opencode:2.4.3

USER root
COPY agent-pod-entrypoint /usr/local/bin/agent-pod-entrypoint
RUN apk add --no-cache bash ca-certificates git openssh-client \
    && chmod 0755 /usr/local/bin/agent-pod-entrypoint \
    && git config --file /etc/agent-pod-gitconfig credential.helper 'store --file /run/agent-pod/git/credentials' \
    && { printf '%s\n' \
        'UserKnownHostsFile /run/agent-pod/ssh-state/known_hosts' \
        'Include /run/agent-pod/ssh/config'; \
        cat /etc/ssh/ssh_config; } > /etc/ssh/ssh_config.agent-pod \
    && mv /etc/ssh/ssh_config.agent-pod /etc/ssh/ssh_config \
    && addgroup -g 1000 agent \
    && adduser -D -u 1000 -G agent -s /bin/bash agent \
    && mkdir -p /home/agent/.config/opencode /home/agent/.local/share/opencode \
        /home/agent/.local/state/opencode /home/agent/.cache /.opencode \
    && chown -R agent:agent /home/agent /.opencode

ENV HOME=/home/agent
USER agent
WORKDIR /workspace
ENTRYPOINT ["/usr/local/bin/agent-pod-entrypoint", "opencode"]
