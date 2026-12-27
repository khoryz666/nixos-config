---
name: release
description: >-
  Release a version of a program: pick the number, write the changelog, tag,
  watch the build and check what users download. Also sets up releasing, and
  private source with public downloads. Use for "release", "publish a version",
  "bump the version", "changelog" or "beta".
---

# release

A tag that is pushed is public. Ask before pushing it unless the user asked for
the release itself.

```
changelog ──▶ version ──▶ checks ──▶ tag ──▶ CI builds and publishes ──▶ check the download
```

## Do a release

1. Find how this project does it: `CONTRIBUTING.md` or `README.md`, a release
   script, the release workflow, the last tag. Follow that. The steps below fill
   the gaps.
2. Be on the main branch, clean and up to date, with its CI green.
3. Read `git log LAST_TAG..HEAD`. Pick the number by semantic versioning. A break
   for users is major, a feature is minor, a fix is patch. A version to try first
   ends in `-beta`, then `-beta.2`.
4. Write the changelog in the format it has. Say what changes for the user, in
   their words. Leave out refactors, tests and commit hashes.
5. Set the version in every file that holds it, lock files included. `git grep`
   the old number to find them.
6. Run the project's checks and try the built program, not only its tests.
7. Commit, tag `vX.Y.Z` and push the branch and that one tag.
8. Follow it with `gh run watch`. A failure before publishing means fix, delete
   the tag here and on the server, and tag again. After publishing, never move a
   tag. Release the next patch.
9. Download the published file as a user would, start it, and check that it shows
   the new version. Check that an installed copy finds the update, if it can.

Report the version, the link, what was checked and what was not.

## Set up releasing

- One command or one tag starts it. CI builds, never a laptop.
- The version has one home. CI fails when the tag and that version differ, or
  when the changelog has no section for it.
- The release notes are that changelog section, not a second text.
- Let the workflow be started by hand as a rehearsal that builds everything and
  publishes nothing.
- Publish a `sha256` beside each file. Build Linux files on an old enough system,
  because they need the C library they were built with or a newer one.
- Write the steps in `CONTRIBUTING.md`, with what to do when it fails.

## Private source, public downloads

- The public repository holds the files, README, licences and changelog. CI of
  the private one fills it, so nobody edits it by hand.
- CI writes there with a token for that one repository and only its contents.
  Token and signing key are CI secrets, never files in either repository.
- The user keeps a copy of the signing key elsewhere, since CI never shows it
  again. Tell them when the token ends and how to renew it.
- Check the licences of what is built in. Some ask for source or parts to link
  again even when the program is closed.
- Before the first push, look through the public files for names, paths, client
  data and debug symbols.
