<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/banner-dark.png">
  <img src=".github/assets/banner-light.png" alt="VMArea runner patch: a small change to the GitHub Actions runner" width="100%">
</picture>

# Runner patch

[![Last commit](https://img.shields.io/github/last-commit/VMArea/runner-patch?style=flat-square&labelColor=0B0C0E&color=C6F432)](https://github.com/VMArea/runner-patch/commits/main)
[![License: MIT](https://img.shields.io/github/license/VMArea/runner-patch?style=flat-square&labelColor=0B0C0E&color=C6F432)](LICENSE)

The change we make to the [GitHub Actions runner](https://github.com/actions/runner) on [VMArea CI runners](https://vmarea.com/en/runners/), so that standard cache steps use a cache close to the machine. It is not made or endorsed by GitHub.

<p>
  <a href="https://docs.vmarea.com/en/ci-runners/cache/"><picture><source media="(prefers-color-scheme: dark)" srcset=".github/assets/docs-dark.svg"><img src=".github/assets/docs-light.svg" alt="" width="16" height="16" align="absmiddle"></picture>&nbsp;Docs</a>&nbsp;&nbsp;
  <a href="https://vmarea.com/en/contact/"><picture><source media="(prefers-color-scheme: dark)" srcset=".github/assets/support-dark.svg"><img src=".github/assets/support-light.svg" alt="" width="16" height="16" align="absmiddle"></picture>&nbsp;Support</a>
</p>

## What it changes

The runner tells each step where GitHub's results service is, in the variable `ACTIONS_RESULTS_URL`. With the patch, a step gets the address of a proxy on the same machine if all of this is true:

1. `VMAREA_RESULTS_PROXY` is set for the runner process. Setting it in a workflow has no effect.
2. The original address is on `results-receiver.actions.githubusercontent.com`.
3. The step does not have `VMAREA_CACHE` set to `off`.

The proxy sends cache calls to the nearby cache and passes everything else, such as artifacts, to GitHub unchanged. The patch does not touch the runner's checks, permissions, updates or logs.

## Turn it off

Set this for a workflow, a job or a step, and keep the quotes:

```yaml
env:
  VMAREA_CACHE: "off"
```

## Build it

You need Docker and the official runner package. Compare its checksum with the [release notes](https://github.com/actions/runner/releases) first.

```sh
VERSION=2.339.1
./build.sh --version "$VERSION" --runtime linux-x64 \
  --package "actions-runner-linux-x64-$VERSION.tar.gz" --out out
```

The script takes the source of that release, applies [`results-url.patch`](results-url.patch), runs its tests and writes `Runner.Worker.dll` with a `SHA256SUMS` file. That is the only file to replace in the official package. For Windows, use `win-x64` and the Windows package; the tests run only for Linux.

Exit code 3 means that the patch does not fit the release. Use the official runner then.

## Contributing

This repository shows what runs on our machines, so we do not take feature requests. If you find a mistake in the patch, write to [hello@vmarea.com](mailto:hello@vmarea.com), or to [security@vmarea.com](mailto:security@vmarea.com) if it is a security problem.

## License

[MIT](LICENSE), the same as the runner. The runner is copyright 2019 GitHub.
