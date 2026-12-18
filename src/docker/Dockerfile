# The upstream Postgres image, with one change: it starts as its own postgres
# user, not as root.
#
# Upstream starts as root and steps down to that user. It does not need to:
# its entrypoint allows for being started as the user directly. Setting the
# user here means the image cannot start as root by default anywhere, not
# only under this project's manifests, and it satisfies a pod's
# runAsNonRoot, which wants a numeric user that is not 0.
#
# The digest is the multi-platform index the tag named when committed and the
# last release ran. Docker pushes the tag again whenever it rebuilds the image,
# and the build then stops until this is adjusted to match.
FROM docker.io/library/postgres:18.7-trixie@sha256:768da55bc59463b98ff61568830df30af8bd092a37cd58b96de65ce3ceb8b2a1

USER 999:999
