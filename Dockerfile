FROM nousresearch/hermes-agent:v0.23.3@sha256:3e9fe4c6ef36490f43aa0d0d80f9df64e9c92a576eee3042f1a97c8813c05355

LABEL org.opencontainers.image.title="k9s-hermes-agent" \
      org.opencontainers.image.description="Kubernetes-ready Nous Research Hermes Agent" \
      org.opencontainers.image.source="https://github.com/NousResearch/hermes-agent" \
      org.opencontainers.image.version="v0.23.3" \
      org.opencontainers.image.licenses="MIT"

# Run the always-on messaging gateway by default. Override the command for
# interactive CLI/TUI use or for administrative commands.
CMD ["gateway", "run"]
