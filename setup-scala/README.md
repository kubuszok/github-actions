# setup-scala

One step that prepares a Scala job: coursier, a JVM, sbt and scala-cli, all resolving Maven Central
artifacts from [Google's mirror of Maven Central](https://storage-download.googleapis.com/maven-central/index.html)
first, with `repo1.maven.org` as the fallback. `repo1` rate-limits GitHub-hosted runners (HTTP 429),
which fails CI jobs at random.

```yaml
steps:
  - uses: actions/checkout@v7
  - uses: kubuszok/github-actions/setup-scala@main
    with:
      jvm: temurin:17.0.15        # optional
      apps: sbt scala-cli:1.19.0  # optional, default: sbt scala-cli
  - run: sbt test
```

It runs, in order:

1. [`maven-central-mirror`](../maven-central-mirror/README.md)'s configuration: `COURSIER_REPOSITORIES`
   (cs, scala-cli, Mill), a scala-cli config without repo1 "newer version" lookups, `~/.sbt/repositories`
   (sbt launcher) and a global sbt setting (builds and meta-builds, sbt 1 and 2). It also exports
   `MAVEN_CENTRAL_MIRROR`.
2. [`coursier/cache-action`](https://github.com/coursier/cache-action), unless `cache: false`.
3. [`coursier/setup-action`](https://github.com/coursier/setup-action) with `jvm`, `apps` and the mirror
   as `customRepositories`. `cs install` resolves apps from the repositories named in their descriptors
   (`central`) and ignores `COURSIER_REPOSITORIES`; `customRepositories` are tried before those, so the
   apps come from the mirror too, with repo1 still as the fallback.

| Input | Default | |
|---|---|---|
| `jvm` | coursier/setup-action's | JVM to install, e.g. `temurin:17.0.15`, `zulu:25` |
| `apps` | `sbt scala-cli` | coursier apps, optionally pinned (`scalafmt:3.11.5`); empty installs none |
| `cache` | `true` | `false` when the job caches `~/.cache/coursier`, `~/.sbt`, `~/.ivy2` itself |
| `mirror` | Google's US mirror | Maven Central mirror root |

Jobs that install Java and sbt some other way (`actions/setup-java` + `sbt/setup-sbt`) use
`maven-central-mirror` alone. On Windows runners without `unzip`, install it before this step:
coursier/setup-action needs it to unpack its launcher.
