# Maven Central mirror

`repo1.maven.org` rate-limits GitHub-hosted runners (HTTP 429), which fails CI jobs at random.
This action makes every JVM tool of the job resolve Maven Central artifacts from
[Google's Cloud Storage mirror of Maven Central](https://storage-download.googleapis.com/maven-central/index.html)
first, and fall back to `repo1.maven.org` when the mirror does not have a file yet (it syncs
several times a day, so a just-released artifact can be missing for a few hours).

```yaml
steps:
  - uses: actions/checkout@v7
  - uses: kubuszok/github-actions/maven-central-mirror@main
  - uses: coursier/setup-action@v3
    with:
      customRepositories: ${{ env.MAVEN_CENTRAL_MIRROR }}
      apps: sbt
  # ...then sbt/setup-sbt, sbt, scala-cli, cs...
```

To also install coursier, a JVM, sbt and scala-cli, use [`setup-scala`](../setup-scala/README.md),
which runs this configuration and `coursier/setup-action` in one step.

Put it after `actions/checkout` and before the first step that installs or runs a JVM tool,
in every job (configuration does not carry over between jobs).

| Tool | How | Effect |
|---|---|---|
| `cs`, scala-cli, Mill | `COURSIER_REPOSITORIES=ivy2Local\|<mirror>\|central` in `$GITHUB_ENV` | default repositories |
| `coursier/setup-action` (`apps:`, default `sbtn`) | `MAVEN_CENTRAL_MIRROR` in `$GITHUB_ENV`, passed as `customRepositories` | apps tried from the mirror before the `central` of their descriptors |
| scala-cli | `SCALA_CLI_CONFIG` with `suppress-warning.outdated-dependencies-files` | no "newer version" lookups on repo1 |
| sbt launcher | `~/.sbt/repositories` (`local`, mirror, `maven-central`) | sbt's own boot jars |
| sbt 1.x / 2.x builds and meta-builds | global `maven-central-mirror.sbt` in `~/.sbt/1.0` and sbt 2's config dir | mirror in Maven Central's place in `externalResolvers` and `sbtResolvers`, repo1 moved to the end |

Nothing in the repositories is changed: builds keep their own resolvers (snapshots, Android, local),
and local development is untouched. Documentation snippet runners need no changes either,
since scala-cli and coursier pick the configuration up from the environment.

Notes:

* `cs install` (which `coursier/setup-action` runs for `apps:`, `sbtn` when the input is left out)
  looks an app's version up in every repository of its descriptor, `central` for sbt, sbtn, scalafmt
  and scala-cli, merges the answers and ignores `COURSIER_REPOSITORIES`. Even with the mirror given
  as `-r` (setup-action's `customRepositories`) that lookup reaches repo1. Install apps with
  [`setup-scala`](../setup-scala/README.md), which uses descriptors that list only the mirror. Don't use
  setup-action's `mirrors:` input for this: a mirror replaces repo1 instead of falling back to it.

* Coursier tries repositories in order and moves on when a file is *missing*. A repository that
  answers 429 is retried with back-off, not skipped, which is why the mirror goes first and repo1
  last.
* A step-level `env: COURSIER_REPOSITORIES: ...` overrides the job-wide value; include the mirror there.
* sbt `scripted` tests start sbt with their own global base, so they do not see the global setting.
