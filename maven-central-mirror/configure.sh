#!/usr/bin/env bash
# Configure coursier, scala-cli, the sbt launcher and sbt builds to resolve from a Maven Central
# mirror first, with repo1.maven.org as the fallback. Used by maven-central-mirror and setup-scala.
# Input: MIRROR (mirror root URL). Writes to $GITHUB_ENV, $RUNNER_TEMP and $HOME.
set -euo pipefail
mirror="${MIRROR%/}/"

# coursier CLI, coursier/setup-action (`apps:`), scala-cli, mill: default repositories.
# ivy2Local stays first: snippet/docs jobs resolve artifacts from `publishLocal`.
echo "COURSIER_REPOSITORIES=ivy2Local|${mirror%/}|central" >> "$GITHUB_ENV"

# `cs install` (coursier/setup-action `apps:`) resolves apps from the repositories in their
# descriptors ("central"), not from COURSIER_REPOSITORIES. Repositories passed with `-r` are tried
# before those: setup-scala passes the mirror as setup-action's `customRepositories`; a job that calls
# coursier/setup-action itself passes env.MAVEN_CENTRAL_MIRROR there.
echo "MAVEN_CENTRAL_MIRROR=${mirror%/}" >> "$GITHUB_ENV"

# scala-cli asks repo1 directly whether a newer version of each dependency exists,
# whatever the repositories are; that is one request per dependency per run.
# scala-cli refuses a config whose directory others can read (`scala-cli config ...` fails with
# "Config DB error: ... has wrong permissions"), so it gets a private directory of its own.
scala_cli_dir="$RUNNER_TEMP/scala-cli-config"
mkdir -p "$scala_cli_dir" && chmod 700 "$scala_cli_dir"
scala_cli_config="$scala_cli_dir/config.json"
printf '{\n  "suppress-warning": {\n    "outdated-dependencies-files": true\n  }\n}\n' > "$scala_cli_config"
chmod 600 "$scala_cli_config"
echo "SCALA_CLI_CONFIG=$scala_cli_config" >> "$GITHUB_ENV"

# sbt launcher (sbt-launch.jar, the `sbt` runner of sbt/setup-sbt and coursier): boot resolution
# of sbt itself. Without sbt.override.build.repos it does not touch build resolvers.
mkdir -p "$HOME/.sbt"
printf '[repositories]\n  local\n  google-maven-central: %s\n  maven-central\n' "$mirror" > "$HOME/.sbt/repositories"

# sbt builds: a global setting is applied to every project of every build, meta-builds included.
# `resolvers += ...` would not do: sbt puts user resolvers AFTER Maven Central.
global_sbt="$(cat <<EOF
// Written by kubuszok/github-actions/maven-central-mirror: resolve from the Maven Central mirror
// before repo1.maven.org (which rate-limits CI runners); repo1 stays in the chain as a fallback.
def kubuszokMavenCentralMirrorFirst(resolvers: Seq[Resolver]): Seq[Resolver] = {
  val mirror = "google-maven-central" at "$mirror"
  def isCentral(r: Resolver): Boolean = r match {
    case m: MavenRepository => m.root.stripSuffix("/") == "https://repo1.maven.org/maven2"
    case _                  => false
  }
  val rs = resolvers.filterNot(_.name == mirror.name)
  val i  = rs.indexWhere(isCentral)
  if (i < 0) rs else rs.patch(i, Seq(mirror), 0)
}
externalResolvers := kubuszokMavenCentralMirrorFirst(externalResolvers.value)
sbtResolvers := kubuszokMavenCentralMirrorFirst(sbtResolvers.value)
EOF
)"
# sbt 1.x: ~/.sbt/1.0. sbt 2.x: $SBT_CONFIG_HOME, else %LOCALAPPDATA%\sbt on Windows,
# else ${XDG_CONFIG_HOME:-~/.config}/sbt; then /2. Writing to a directory sbt does not use is harmless.
dirs=("$HOME/.sbt/1.0" "${XDG_CONFIG_HOME:-$HOME/.config}/sbt/2")
if [ -n "${SBT_CONFIG_HOME:-}" ]; then dirs+=("$SBT_CONFIG_HOME/2"); fi
if [ "$RUNNER_OS" = "Windows" ] && [ -n "${LOCALAPPDATA:-}" ]; then dirs+=("$(cygpath -u "$LOCALAPPDATA")/sbt/2"); fi
for dir in "${dirs[@]}"; do
  mkdir -p "$dir"
  printf '%s\n' "$global_sbt" > "$dir/maven-central-mirror.sbt"
done

echo "Maven Central mirror: $mirror (fallback: https://repo1.maven.org/maven2/)"
