# Repository dispatch

Send a `repository_dispatch` event to a repository on GitHub.com. Use this action on a Linux x86-64 runner with Docker.

## Example

This step sends the current commit ID to another repository. Replace `my-org/downstream` with the target repository. Store a token with **Contents: write** access to that repository in the `DISPATCH_TOKEN` secret.

```yaml
- uses: docker://ghcr.io/ponylang/repository-dispatch:0.1.0
  with:
    token: ${{ secrets.DISPATCH_TOKEN }}
    repository: my-org/downstream
    event-type: image-pushed
    client-payload: '{"sha": "${{ github.sha }}"}'
```

The target repository needs a workflow on its default branch to run a job for this event. The workflow can read `github.event.client_payload.sha`.

```yaml
on:
  repository_dispatch:
    types: [image-pushed]
```

## Inputs

When you use the Docker image directly, supply all four inputs under `with`. The defaults in the table apply only when GitHub loads `action.yml`.

| Input | Value | Default in `action.yml` |
| --- | --- | --- |
| `token` | GitHub token with permission to send the event | `github.token` |
| `repository` | Target in `owner/repo` format | `github.repository` |
| `event-type` | Event name, up to 100 characters | Required |
| `client-payload` | JSON object with up to 10 top-level properties | `{}` |

To send an event to the current repository, set `repository` to `${{ github.repository }}` and `token` to `${{ github.token }}`. Give the job `contents: write` permission. Use `'{}'` for an empty payload. Keep secrets out of the payload. GitHub requires a payload smaller than 64 KB.

The action succeeds when GitHub accepts the event. It has no outputs. It does not wait for a workflow to run. If the connection fails, check for delivery before you retry. A second dispatch can start duplicate jobs.

## Development

Run `make test-image` for the Pony tests. Run `make integration` on x86-64 Linux to build the image, package the static executable and test it against a local HTTPS server. The tests send no events to GitHub. Run `make lint` with Corral and the nightly Pony toolchain. See the [release process](RELEASE_PROCESS.md) for publishing instructions.
