pragma Singleton
import Quickshell

// irori's version. release-please rewrites the marked line when its release PR is merged
// (.github/workflows/release.yml); don't edit it by hand. Shown in Settings > About.
Singleton {
  readonly property string version: "0.10.0" // x-release-please-version
}
