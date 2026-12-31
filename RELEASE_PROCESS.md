# Release repository-dispatch

Start from a clean clone at the approved commit on `origin/main`. Check that the merged PR passed its checks. Replace `0.1.0` with the new version in these commands.

```bash
git tag release-0.1.0
git push origin release-0.1.0
```

The preparation workflow updates the changelog and version. It tags the action with a reference to the prebuilt image and resets `runs.image` to `Dockerfile` in `action.yml` on main. Fetch the tags and check that `git show 0.1.0:action.yml` uses `docker://ghcr.io/ponylang/repository-dispatch:0.1.0`.

The release workflow publishes the image, the static Linux archive and its SHA-512 checksum. Before it publishes the notes, the announcement workflow checks the checksum and compares the executable in the archive with the one in the image.

For the first release, check that the versioned image is public. Pull it from a runner without registry credentials. If the package is private, set its visibility to public before you rerun the announcement.

If an upload fails, rerun the publish job before the announcement. If the announcement fails, rerun that job. If the uploads succeed but no announcement starts, check for the remote tag with `git ls-remote --tags origin refs/tags/announce-0.1.0`. If the tag exists, check the Actions run history before you proceed. Only if the tag is missing, run `git fetch origin --tags` and inspect `git log 0.1.0..origin/main`. Tag the commit that resets `runs.image` to `Dockerfile` in `action.yml` with `announce-0.1.0` and push that tag.

After the first release, change `@main` in the README example to the published numeric tag. The release bot updates numeric tags on later releases.

## Nightly images

Run Nightlies on main to test and publish an image with a UTC `YYYYMMDD` tag under `ghcr.io/ponylang/nightly/repository-dispatch`. Check that users can pull the image and that the repository has admin access to the package. The workflow removes tags older than 90 days.
