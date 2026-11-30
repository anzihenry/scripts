---
title: zsh-kit versioning and offline delivery
status: current
owner: project-maintainers
updated: 2026-11-30
---

# zsh-kit versioning and offline delivery

[中文](releasing-zsh-kit.md)

zsh-kit is versioned independently of macos-scripts. The current component is **0.2.1 and unreleased**; this round performed no push, tag, upload, or external repository creation.

## Version rules

- Three-part decimal version `major.minor.patch`, with no leading zeros.
- 0.x minor versions are for public API additions, contract tightening, or migrations that consumers must review; patches keep the public contract.
- When changing the component, update `packages/zsh-kit/VERSION`, `CHANGELOG.md`, README, and `API.txt` when needed.
- Component versions, application versions, template-generated APP_VERSION, and a project's APP_KIT_VERSION are independent. Upgrading a dependency only updates APP_KIT_VERSION and the vendor.

## Delivery order

1. Review the API and changelog, run the full regression per the [development guide](development.en.md), and record platform coverage and gaps.
2. Commit the component sources. The component directory must be clean and every published file tracked; ignored files must not slip into the package.
3. Static check: `zsh tools/package_zsh_kit.sh --check packages/zsh-kit`.
4. Build a new directory artifact (the target must not exist):

   ```sh
   ZSH_KIT_SOURCE_URL=https://github.com/anzihenry/scripts \
     zsh tools/package_zsh_kit.sh --build packages/zsh-kit /path/to/artifacts/zsh-kit-0.2.1
   ```

5. Run the standalone package validation from the development guide on the artifact, then review `.zsh-kit-manifest` and confirm the version, source revision, `source_dirty=false`, and per-file digests.
6. Have the consumer explicitly diff/sync, update APP_KIT_VERSION, and run its own tests. Commit the vendor manifest and changes. Publishing/tagging/uploading are separate follow-up operations.

The artifact is a directory that works without Git or network access and does not depend on the original repository. The same source commit produces the same payload digests and manifest; directory mtimes, inodes, or identical compressed archive bytes are not promised. The tool does not execute the component being packaged; tests run explicitly in the validation step.

The source URL defaults to the Git origin; when it contains a local SSH alias, pass a confirmed reachable address through `ZSH_KIT_SOURCE_URL`. Never put credentials in the URL. The manifest only proves that the recorded content matches the file digests; it is not a publisher signature, and source authenticity depends on the trusted repository and review.

Manifest validation also checks the format, version consistency with VERSION, the revision/dirty field format, and every payload digest. General sync allows explicitly marked dirty/unversioned local development snapshots; the release builder requires committed sources and re-checks HEAD and cleanliness after copying. If sources change during the build, the tool fails and explicitly forbids publishing that artifact.

## Consumers and rollback

The example currently vendors a clean commit of component 0.2.1. `tests/fixtures/vendor/zsh-kit-0.1.0` is an immutable old-consumer baseline and is not used for new projects. The two serve different purposes; never rewrite the baseline just to make tests pass.

The sync tool is upgraded together with `scripts/lib/artifact_runtime.sh`. Stop consumers while syncing; on an error, check the reported backup path. A normal rollback restores the whole vendor and APP_KIT_VERSION in one commit through Git, not just the VERSION file. Restart processes before validating again; hot upgrades are not supported.
