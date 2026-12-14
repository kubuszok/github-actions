# github-actions

Reusable GitHub Actions shared by the kubuszok repositories.

| Action | Use |
|--------|-----|
| [`setup-scala`](setup-scala/README.md) | Install coursier, a JVM, sbt and scala-cli in one step, everything resolving from Google's Maven Central mirror first (repo1 as the fallback). |
| [`maven-central-mirror`](maven-central-mirror/README.md) | Resolve Maven Central artifacts from Google's mirror first, with repo1.maven.org as the fallback (coursier, sbt, scala-cli, Mill). |

Reference an action as `kubuszok/github-actions/<action>@main`.
