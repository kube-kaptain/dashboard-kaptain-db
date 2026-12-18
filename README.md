# Dashboard Kaptain Db

The Kaptain dashboard's database: Postgres as a StatefulSet with a volume
claim. The image is the upstream one, pinned by digest, with one change: it
starts as its own `postgres` user, never as root.

It is one Postgres with one volume. It is not a cluster, and it holds a few
weeks of history that the agents would fill again, so it is sized and run as
something that can be rebuilt.


## Image

- Upstream: `docker.io/library/postgres`
- Tag and digest: the `FROM` line of `src/docker/Dockerfile`

The digest is that of the multi-platform index, so both architectures are
pinned. To move to a newer build, change the tag and the digest together.

Upstream starts as root and steps down to the `postgres` user. The Dockerfile
adds one line, `USER 999:999`, so the image starts as that user wherever it
is run. Nothing in it is run at build time, so neither architecture is built
under emulation.

The build tests it: each image's user is checked, and the one for the
machine doing the build is started the way the StatefulSet starts it, with a
read-only root and every capability dropped.


## Versioning

The first two parts are Postgres's own version. The third counts releases of
this project on that version: `18.7.1` is the first packaging of Postgres
18.7.

Postgres keeps its data in a folder named for its major version. Moving to a
new major version therefore starts with an empty database, not a broken one.
Carrying the data across is a job to plan, not something a release does.


## What Runs

| Manifest                   | What it is                                                         |
|----------------------------|--------------------------------------------------------------------|
| `statefulset.yaml`         | One Postgres pod with its volume claim                             |
| `service.yaml`             | Where the api and the schema Job connect: port 5432                |
| `service-headless.yaml`    | The StatefulSet's governing Service                                |
| `secret.template.yaml`     | The two users' passwords, filled when the environment deploys      |

The database and its owner are both named `dashboard`.

The pod runs as the `postgres` user from the start, with no root, a
read-only root filesystem and every capability dropped. Postgres writes in
three places only, each a mount: its data, its socket folder and `/tmp`.

The manifests are written by hand, not generated. The generators cannot yet
set a group for the volume or add the two scratch mounts. Both are listed in
`AddGenSupportFor.md` in `buildon-github-actions`.


## What an Environment Sets

Four secrets, none with a default:

| Token                               | What it is                                               |
|-------------------------------------|----------------------------------------------------------|
| `DashboardKaptainDb/SchemaUser`     | The name of the user that makes schema changes           |
| `DashboardKaptainDb/SchemaPassword` | Its password                                             |
| `DashboardKaptainDb/ApiUser`        | The name of the user the api reads and writes rows as    |
| `DashboardKaptainDb/ApiPassword`    | Its password                                             |

The two users must have different names.

Postgres takes the schema user's name and password only when it first
creates the database. The api's user is made by the schema Jobs, which give
it its password and its rights each time they run. Give the api's user a new
name and the Jobs make a user of that name; the one of the old name is left
as it was.
Changing the secret later does not change it in the database.


## Configuration

| Token                                                      | Default                  | What it is                            |
|------------------------------------------------------------|--------------------------|---------------------------------------|
| `DashboardKaptainDb/StorageSize`                           | `10Gi`                   | The size of the volume claim          |
| `DashboardKaptainDb/CpuRequest`                            | `100m`                   | CPU requested                         |
| `DashboardKaptainDb/Memory`                                | `512Mi`                  | Memory requested, and the limit       |
| `DashboardKaptainDb/EphemeralStorage`                      | `256Mi`                  | Scratch disk requested, and the limit |
| `DashboardKaptainDb/EnvironmentDockerRegistryAndNamespace` | `ghcr.io/kube-kaptain`   | Where the image is pulled from        |
| `DashboardKaptainDb/StorageClassName`                      | No default, **required** | The storage class of the volume claim |

The storage class name must be provided, on AWS gp3 is a good choice. A
database's disk is not something to leave up to luck and a default if there
even is one. It is fixed for the life of the volume, but since the data in this
database is essentially ephemeral you could change class by deleting and then
recreating. Same goes for the passwords which once set are fixed - however in
the case of the passwords you could manually change them to get that without a
full replacement.

The docker registry and namespace can work off defaults for getting started,
however once you're up and running it's best to rehost the images for security
and reliability, once you have simply override that configuration option with
whatever values you need to get it pulling from your registry and repo. If that
means patching in an image-pull-secret field you can easily do that using yq
patch files processed by the environment build.


## Structure

- `KaptainPM.yaml` - build configuration
- `src/docker/Dockerfile` - the upstream image and the one line added to it
- `.github/bin/test-docker-image.bash` - the build's test of the image
- `src/kubernetes/` - the manifests
- `src/defaults/DashboardKaptainDb/` - the default for each token above
