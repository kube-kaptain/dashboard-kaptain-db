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
FROM docker.io/library/postgres:18.7-trixie@sha256:5bf055c7e002b432aea71501b03b09c53097f68e4456a87529efb48637fae579

USER 999:999
