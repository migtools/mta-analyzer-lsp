FROM registry.access.redhat.com/ubi9/go-toolset:1.26 AS builder
COPY --chown=1001:0 . /workspace

WORKDIR /workspace/external-providers/nodejs-external-provider
ENV GOEXPERIMENT strictfipsruntime
RUN CGO_ENABLED=1 go build -tags strictfipsruntime -a -o nodejs-external-provider main.go

FROM registry.redhat.io/ubi9/ubi:latest

ENV NODEJS_VERSION=18

RUN dnf install -y --setopt=install_weak_deps=False nodejs openssl tar gzip && \
    dnf clean all && \
    rm -rf /var/cache/dnf
COPY --from=builder /workspace/hack/build/typescript.tgz typescript.tgz
COPY --from=builder /workspace/hack/build/typescript-language-server.tgz typescript-language-server.tgz
# The vendored archives are self-contained. Install their declared binaries
# directly so npm and its bundled dependencies are absent from the image.
RUN install -d /usr/local/lib/node_modules/typescript /usr/local/lib/node_modules/typescript-language-server && \
    tar -xzf typescript.tgz --strip-components=1 -C /usr/local/lib/node_modules/typescript && \
    tar -xzf typescript-language-server.tgz --strip-components=1 -C /usr/local/lib/node_modules/typescript-language-server && \
    ln -s ../lib/node_modules/typescript/bin/tsc /usr/local/bin/tsc && \
    ln -s ../lib/node_modules/typescript/bin/tsserver /usr/local/bin/tsserver && \
    ln -s ../lib/node_modules/typescript-language-server/lib/cli.mjs /usr/local/bin/typescript-language-server && \
    chmod 0755 /usr/local/bin/tsc /usr/local/bin/tsserver /usr/local/bin/typescript-language-server && \
    typescript-language-server --version && \
    rm typescript.tgz typescript-language-server.tgz

WORKDIR /addon
RUN chgrp -R 0 /addon && chmod -R g=u /addon
USER 1001

COPY --from=builder /workspace/external-providers/nodejs-external-provider/nodejs-external-provider /usr/local/bin/nodejs-external-provider
COPY --from=builder /workspace/LICENSE /licenses/

ENV HOME /addon
ENTRYPOINT ["/usr/local/bin/nodejs-external-provider"]

LABEL \
        description="Migration Toolkit for Applications - Node.js External Provider" \
        io.k8s.description="Migration Toolkit for Applications - Node.js External Provider" \
        io.k8s.display-name="MTA - Node.js External Provider" \
        io.openshift.maintainer.project="MTA" \
        io.openshift.tags="migration,modernization,mta,tackle,konveyor" \
        summary="Migration Toolkit for Applications - Node.js External Provider"
