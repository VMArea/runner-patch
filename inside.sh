#!/usr/bin/env bash
# inside.sh: the part of build.sh that runs in the .NET SDK container. It gets the source of the release, checks that it is the
# source the official package was made from, applies the patch, runs its tests and writes the changed library to /out.
# Exit code 3: the patch does not fit this release. Every other code than 0 is a failed build.
set -euo pipefail

export HOME=/tmp/home DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1
mkdir -p "$HOME"
unfit() { echo "runner-patch: $1" >&2; exit 3; }

git -c advice.detachedHead=false clone -q --depth 1 --branch "v$RUNNER_VERSION" https://github.com/actions/runner.git /tmp/src
cd /tmp/src/src
commit="$(git rev-parse HEAD)"
tr -d '\0' < /package/bin/Runner.Sdk.dll | grep -aqF "$commit" || { echo "runner-patch: the official package was not made from $commit" >&2; exit 1; }

git apply --check /patch/results-url.patch || unfit "the patch does not apply to $RUNNER_VERSION"
git apply /patch/results-url.patch

# The project files take the target system from the build machine, so it is named here. The audit of packages would
# stop the build of an old release whenever a new advisory appears.
case "$RUNTIME" in win-*) os=Windows ;; *) os=Linux ;; esac
props=(-c Release "-p:PackageRuntime=$RUNTIME" "-p:RuntimeIdentifier=$RUNTIME" "-p:Version=$RUNNER_VERSION" "-p:BUILD_OS=$os" -p:NuGetAudit=false)
dotnet msbuild -v:q -t:GenerateConstant "-p:PackageRuntime=$RUNTIME" "-p:RunnerVersion=$RUNNER_VERSION" dir.proj
dotnet restore -v:q "${props[@]:2}" Runner.Worker/Runner.Worker.csproj
dotnet build --no-restore -v:q "${props[@]}" -o /tmp/worker Runner.Worker/Runner.Worker.csproj || unfit "the patched source of $RUNNER_VERSION does not compile"

if [ "$RUNTIME" = linux-x64 ]; then
  test_props=(-c Release "-p:PackageRuntime=$RUNTIME" "-p:BUILD_OS=$os" -p:NuGetAudit=false)
  dotnet restore -v:q "${test_props[@]:2}" Test/Test.csproj
  dotnet build --no-restore -v:q "${test_props[@]}" Test/Test.csproj || unfit "the tests do not compile with $RUNNER_VERSION"
  dotnet test --no-build "${test_props[@]}" --filter "${TEST_FILTER:-FullyQualifiedName~ResultsUrlL0}" Test/Test.csproj || unfit "the tests fail with $RUNNER_VERSION"
fi
install -m 644 /tmp/worker/Runner.Worker.dll /out/Runner.Worker.dll
echo "$commit" > /out/commit
