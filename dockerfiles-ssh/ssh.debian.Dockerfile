# ## Overview
# Configuration and definition file for ssh.debian.Dockerfile.
#
# ## Usage
# Processed automatically during build or runtime.

FROM debian:bookworm-slim

ARG SSH_PUBKEY

RUN mkdir -p /root/.ssh /run/sshd && \
    chmod 0700 /root/.ssh && \
    printf '%s\n' "${SSH_PUBKEY}" > /root/.ssh/authorized_keys && \
    chmod 0600 /root/.ssh/authorized_keys && \
    apt-get update -qq && \
    apt-get install -y openssh-server && \
    ssh-keygen -A && \
    printf '\nPasswordAuthentication no\n' >> /etc/ssh/sshd_config && \
    rm -rf /var/lib/apt/lists/*

EXPOSE 22

ENTRYPOINT ["/bin/sh", "-c", "mkdir -p /run/sshd && exec /usr/sbin/sshd -D"]
