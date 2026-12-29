# The upstream Postgres image, with one change: it starts as its own postgres
# user, not as root.
#
# Upstream starts as root and steps down to that user. It does not need to:
# its entrypoint allows for being started as the user directly. Setting the
# user here means the image cannot start as root by default anywhere, not
# only under this project's manifests, and it satisfies a pod's
# runAsNonRoot, which wants a numeric user that is not 0.
#
# Consumes our in-house postgres retag for stability and layer cache efficiency
#
# The digest is for/from the multi-platform index/manifest.
FROM ghcr.io/kube-kaptain/image/image-postgres:18.7.1@sha256:bdf8e705171bea5df0217d03560b9927bbd0874d6e1e724c2a2fa7874849af62

USER 999:999
