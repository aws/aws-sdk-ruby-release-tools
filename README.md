## Shared release tools for AWS SDK for Ruby 1P gems

Common release tasks intended to be included as a submodule. See the internal runbook for full instructions.

### Releasing

Releases take two steps, because the gem repositories require a pull request to change `main`:

1. `VERSION=x.y.z bundle exec rake release` runs the tests, bumps `VERSION` and `CHANGELOG.md` on a `release-vx.y.z` branch, and opens a pull request.
2. Merge the pull request, then run `VERSION=x.y.z bundle exec rake release:finish`. It builds and pushes the gem from the merged `main`, tags the merged commit, and creates the GitHub release.

Both steps need `AWS_SDK_FOR_RUBY_GH_TOKEN` (a personal access token with `repo` and `workflow` scope) and `~/.gem/credentials`. Progress is checkpointed in `.release/<version>/`, so a failed step can be re-run. Delete `.release/` to abandon a release.

## License

This project is licensed under the Apache-2.0 License.

