# Dashboard Kaptain Db

Repackaged PostgreSQL, run with a StatefulSet including a volume claim. The
image is the upstream one, pinned by digest, with one change: it starts as its
own `postgres` user, not as root.

It's a small single PostgreSQL instance not a cluster thereof. It only holds a
few weeks of history of a finite number of environments with finite workloads
in them. The default resource allocations are modest - if you find it OOMing or
slow from CPU starvation raise the memory setting or CPU requests value.


## Image

- Upstream: `docker.io/library/postgres`
- Tag and digest: the `FROM` line of `src/docker/Dockerfile`

The digest is that of the multi-platform index, so both architectures are
pinned. To move to a newer build, change the tag and the digest together.

Upstream starts as root and steps down to the `postgres` user. The Dockerfile
adds one line, `USER 999:999`, so the image starts as that user wherever it
is run.

The build tests it: each image's user is checked, and the one for the
machine doing the build is started the way the StatefulSet starts it, with a
read-only root and every capability dropped.


## Versioning

The first two parts are Postgres's own version. The third counts releases of
this project on that version: `18.7.1` is the first packaging of Postgres
18.7.

Postgres keeps its data in a folder named for its major version. Moving to a
new major version therefore starts with an empty database, not a broken one.


## Kubernetes Resources

Manifests can be found in `src/kubernetes/` and are listed below.

| Manifest                | Description                                                   |
|-------------------------|---------------------------------------------------------------|
| `statefulset.yaml`      | One Postgres pod with its volume claim                        |
| `service.yaml`          | Where the api and the schema Job connect: port 5432           |
| `service-headless.yaml` | The StatefulSet's governing Service                           |
| `secret.template.yaml`  | The two users' passwords, filled when the environment deploys |

The database and its owner are both named `dashboard`.

The pod runs as the `postgres` user from the start, with no root, a
read-only root filesystem and every capability dropped. Postgres writes in
three places only, each a mount: its data, its socket folder and `/tmp`.


## Database Credentials

Credentials for a DDL able schema user and a day to day read/write user for the API.

| Token                               | Description                                      |
|-------------------------------------|--------------------------------------------------|
| `DashboardKaptainDb/SchemaUser`     | The name of the user that makes schema changes   |
| `DashboardKaptainDb/SchemaPassword` | Its password                                     |
| `DashboardKaptainDb/ApiUser`        | The name of the user the api reads and writes as |
| `DashboardKaptainDb/ApiPassword`    | Its password                                     |

The two users must have different names.

Postgres takes the schema user's name and password only when it first
creates the database. The api's user is made by the schema Jobs, which give
it its password and its rights each time they run. Give the api's user a new
name and the Jobs make a user of that name; the one of the old name is left
as it was.
Changing the secret later does not change it in the database.


## Configuration

| Token                                                      | Default                  | Description                           |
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

- `KaptainPM.yaml`                     - build configuration
- `src/docker/Dockerfile`              - a single security change over upstream
- `.github/bin/test-docker-image.bash` - the build's test of the image
- `src/kubernetes/`                    - the manifests
- `src/defaults/DashboardKaptainDb/`   - defaults for some of the above tokens
