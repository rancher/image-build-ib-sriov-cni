ARG BCI_IMAGE=registry.suse.com/bci/bci-nano:16.0
ARG GO_IMAGE=rancher/hardened-build-base:v1.24.13b1

# Build the project
FROM ${GO_IMAGE} as builder
RUN set -x && \
    apk --no-cache add \
    git \
    make
ARG TAG=v1.2.1
RUN git clone --depth=1 https://github.com/k8snetworkplumbingwg/ib-sriov-cni
WORKDIR ib-sriov-cni
RUN git fetch --all --tags --prune
RUN git checkout tags/${TAG} -b ${TAG}
RUN make clean && make build 

# Pull userspace (busybox shell + applets) from k3s-root since bci-nano omits them
FROM ${GO_IMAGE} AS k3s-root
ARG TARGETARCH
ARG K3S_ROOT_VERSION=v0.15.2
ADD https://github.com/k3s-io/k3s-root/releases/download/${K3S_ROOT_VERSION}/k3s-root-${TARGETARCH}.tar /opt/k3s-root/k3s-root.tar
RUN tar xvf /opt/k3s-root/k3s-root.tar -C /opt/k3s-root \
 && mkdir -p /opt/k3s-root/usr \
 && mv /opt/k3s-root/bin/aux /opt/k3s-root/usr/sbin \
 && ln -sf ../bin/busybox /opt/k3s-root/usr/sbin/modprobe \
 && ln -sf ../bin/busybox /opt/k3s-root/usr/sbin/mount

# Create the sriov-cni image
FROM ${BCI_IMAGE}
COPY --from=k3s-root /opt/k3s-root/bin /bin/
WORKDIR /
COPY --from=builder /go/ib-sriov-cni/images/entrypoint.sh /
COPY --from=builder /go/ib-sriov-cni/build/ib-sriov /usr/bin/
ENTRYPOINT ["/entrypoint.sh"]
