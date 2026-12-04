# mobile-build-mirror

Pinned copies of third-party archives that the mobile app's builds download, for upstream hosts that stopped serving
them.

Releases here are immutable: once a release is published, its files cannot be replaced or deleted, and its tag cannot
move.

## ONNX Runtime (onnxruntime-c)

ONNX Runtime's CocoaPods podspecs download `pod-archive-onnxruntime-c-<version>.zip` from `download.onnxruntime.ai`,
which no longer serves it.

| Version | Release | Source | SHA-256 |
| --- | --- | --- | --- |
| 1.29.0 | [onnxruntime-c-1.29.0](https://github.com/runahr/mobile-build-mirror/releases/tag/onnxruntime-c-1.29.0) | The archive the app's last successful build downloaded from `download.onnxruntime.ai` on Nov 18, 2026, zipped again from the CocoaPods cache | `969dfc3d9224bc14c604131bcca2788cc0118ebd32f88fb1397c1b9a60bf8def` |

The 1.29.0 library's build info shows the same commit, `2e2543f`, as the iOS framework in Microsoft's signed NuGet
package for 1.29.0. The two were compiled separately, so their bytes differ; the app ships the one above.

To use a release in a podspec:

```ruby
s.source = {
  :http => 'https://github.com/runahr/mobile-build-mirror/releases/download/onnxruntime-c-1.29.0/pod-archive-onnxruntime-c-1.29.0.zip',
  :sha256 => '969dfc3d9224bc14c604131bcca2788cc0118ebd32f88fb1397c1b9a60bf8def'
}
```

### Later versions

Later versions can only come from Microsoft's NuGet package, `Microsoft.ML.OnnxRuntime`. The script
`onnxruntime/build-pod-archive.sh` rebuilds the archive from it:

1. It downloads the package from nuget.org and checks it against the SHA-512 that nuget.org publishes for it.
2. It checks that Microsoft Corporation signed it, with `dotnet nuget verify`.
3. It takes the iOS framework, its headers and the license, and lays them out the way the podspec expects them, as
   the folders `onnxruntime.xcframework` and `Headers` and the file `LICENSE`.
4. It zips them with fixed timestamps, permissions and order, so a version always gives the same file.

It runs on macOS and needs the .NET SDK:

```sh
bash onnxruntime/build-pod-archive.sh 1.30.0 dist
```

The framework in the NuGet package has device, simulator and Mac Catalyst slices; it has no macOS slice. A build
from it is a different binary from the one the app ships, so test face recognition on a device before releasing it.

ONNX Runtime is copyright Microsoft Corporation, under the MIT License: [onnxruntime/LICENSE](onnxruntime/LICENSE).
Each archive includes the same license text.
