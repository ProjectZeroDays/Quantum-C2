# ==============================================================================
# QUANTUM-C2 — Production Container Image (Multi-Stage, Non-Root)
#
# Authorized engagements only. Real code, zero simulated behavior.
# ==============================================================================

# Stage 1: Build & Dependencies
FROM python:3.12-slim-bookworm AS builder

WORKDIR /build

RUN apt-get update && apt-get install -y --no-install-recommends \
    gcc \
    libc6-dev \
    libmagic1 \
    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt ./
RUN pip install --no-cache-dir --prefix=/install -r requirements.txt

# Stage 2: Runtime Environment
FROM python:3.12-slim-bookworm AS runtime

LABEL maintainer="Project Zero Days <projectzerodays@gmail.com>"
LABEL description="Quantum-C2 Enterprise C2 & Penetration Testing Framework"

# Install minimal runtime dependencies (e.g. libmagic)
RUN apt-get update && apt-get install -y --no-install-recommends \
    libmagic1 \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Create dedicated non-root application user and group
RUN groupadd -g 10001 quantum && \
    useradd -u 10001 -g quantum -m -d /home/quantum -s /bin/bash quantum

WORKDIR /app

# Copy installed Python packages from builder
COPY --from=builder /install /usr/local

# Copy application source code
COPY --chown=quantum:quantum . /app

# Prepare writable data directories with strict permissions
RUN mkdir -p /app/logs /app/loot /app/qcli /app/models && \
    chown -R quantum:quantum /app/logs /app/loot /app/qcli /app/models && \
    chmod 700 /app/logs /app/loot /app/qcli

# Switch to non-root user
USER quantum

ENV PYTHONPATH=/app/src
ENV PYTHONUNBUFFERED=1
ENV QCLI_NO_AI=1

# Expose C2 Web listener port
EXPOSE 8080

# Health check verifying Python runtime and registry integrity
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD python3 -c "import quantum_cli; assert len(quantum_cli.ZERO_DAY_REGISTRY) >= 25" || exit 1

ENTRYPOINT ["python3", "quantum_cli.py"]
CMD ["c2"]
