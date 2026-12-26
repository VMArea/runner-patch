# Patch for the GitHub Actions runner

A small source patch for [actions/runner](https://github.com/actions/runner), and a script that builds it. We use it on our CI runner machines, so that the standard cache steps use a cache close to the machine without a change to the workflow.

## What it changes

The runner gives every action the address of GitHub's results service in the variable `ACTIONS_RESULTS_URL`. With the patch, a step gets the address in the machine's variable `VMAREA_RESULTS_PROXY` instead, if all of this is true:

1. The variable `VMAREA_RESULTS_PROXY` of the runner process is set. The same variable in a workflow has no effect.
2. The original address has the host `results-receiver.actions.githubusercontent.com`.
3. The step does not have `VMAREA_CACHE` set to `off`. It can be set for a workflow, a job or a step, or through `GITHUB_ENV`.

In every other case the runner does what the original does. The patch covers the two places that set the address: actions that run with Node.js and actions that run in a container. It changes no check, no permission, no update setting and no log of the runner. The runner's own logs and summaries do not use this address.

At the other end of the address is a proxy on the same machine. It sends cache calls to the nearby cache and passes all other calls, such as artifacts, on to GitHub unchanged.

## Turn it off

```yaml
env:
  VMAREA_CACHE: off
```

## Files

| File | Role |
|---|---|
| `results-url.patch` | The change and its tests |
| `build.sh` | Builds the changed library for one release, `linux-x64` or `win-x64` |
| `inside.sh` | The part of `build.sh` that runs in the build container |

## Build

```
./build.sh --version 2.339.1 --runtime linux-x64 --package actions-runner-linux-x64-2.339.1.tar.gz --out out
```

The script needs Docker and the official package, whose checksum you have compared with the release notes. It takes the source of the release tag, checks that the official package was made from the same commit, applies the patch, runs its tests on Linux and writes `Runner.Worker.dll`. Replace that one file in the official package; everything else stays as GitHub released it. `SHA256SUMS` has the checksums of the official and the new file.

| Exit code | Meaning |
|---|---|
| 0 | Built |
| 3 | The patch does not fit this release: it does not apply, does not compile or fails its tests. Use the official runner |
| other | The build failed for another reason, such as the network |

## License

The runner is copyright (c) 2019 GitHub and available under the MIT license, see `LICENSE`. The patch is available under the same license. This project is not made or endorsed by GitHub.
