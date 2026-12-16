# F104 Jenkins image f104-jenkins:services-v3 (container f104-jenkins-v2), rebuilt after the 2026-12 host wipe.
# Same base and toolset as before: JDK 17 and Node for the develop CI, Python 3 and the Docker CLI for the MR checks.
# install.sh builds it; the build context also holds guard/*.py.
FROM docker:cli AS dockercli
FROM eclipse-temurin:17-jdk AS jdk17
FROM node:22-bookworm-slim AS node

FROM jenkins/jenkins:lts-jdk21
ARG GUARD_RELEASE
USER root
RUN apt-get update \
    && apt-get install -y --no-install-recommends python3 \
    && rm -rf /var/lib/apt/lists/*
COPY --from=dockercli /usr/local/bin/docker /usr/local/bin/docker
COPY --from=jdk17 /opt/java/openjdk /opt/java/jdk-17
COPY --from=node /usr/local/bin/node /usr/local/bin/node
COPY --from=node /usr/local/lib/node_modules /usr/local/lib/node_modules
RUN ln -s ../lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm \
    && ln -s ../lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx
# Root-owned, read-only guard release: the F104-flyway-guard job refuses anything else.
COPY --chown=root:root --chmod=0644 guard/ /opt/f104-migration-guard/releases/${GUARD_RELEASE}/
COPY --chown=root:root --chmod=0644 casc.yaml /usr/share/jenkins/f104/casc.yaml
RUN chmod 0755 /opt/f104-migration-guard /opt/f104-migration-guard/releases /opt/f104-migration-guard/releases/* \
        /usr/share/jenkins/f104 \
    && /opt/java/jdk-17/bin/java -version && node --version && npm --version
USER jenkins
RUN jenkins-plugin-cli --plugins configuration-as-code credentials-binding git plain-credentials timestamper workflow-aggregator
