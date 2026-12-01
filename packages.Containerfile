# The launcher supplies the local base image ID with podman build --from.
FROM localhost/agent-pod-base

USER root
ARG PROJECT_PACKAGES
RUN printf '%s\n' "$PROJECT_PACKAGES" | xargs apk add --no-cache
USER agent
