# Distribute LiveWall with npm

The package includes a universal Mac app and a dependency-free Node.js launcher. npm installation alone does not run any setup scripts. The explicit `install` command checks the app signature and bundle ID before moving it into `~/Applications`.

## Test locally

Use a Mac with Xcode, the Metal compiler, Node.js 20+ and npm. From the repository root run

```sh
bash npm/pack.sh --local
bash Tests/npm.sh build/local/rajisded-livewall-1.0.0.tgz
```

The test installs offline into a temporary home directory. To install on your own Mac, run

```sh
npm install -g ./build/local/rajisded-livewall-1.0.0.tgz
livewall install
livewall open
```

This local build is ad hoc signed and marked private. Use one of the release options below for distribution.

## Publish a release

1. Run `npm login` and `npm whoami`. Confirm that you control the proposed scope `@rajisded`, or replace it in [package.json](../npm/package.json) and the [package README](../npm/README.md). Check that the package name and version are available.
2. Match the npm version to the app’s short version in [Info.plist](../LiveWall/Resources/Info.plist). For example, app version 1.0 maps to npm 1.0.0. Increment both for future releases.
### Ad hoc release

Without a Developer ID, disclose the lack of Apple notarization in the package README. macOS may block the app. Run `bash npm/pack.sh --ad-hoc` and use the resulting tarball in `build/ad-hoc/` for the test, dry run and publish commands below.

### Notarized release

In Xcode choose **Any Mac**, archive LiveWall for both architectures, and use Organizer’s **Developer ID** distribution workflow with your Apple Developer team. Submit for notarization and export the accepted app. If necessary, run `xcrun stapler staple /path/to/LiveWall.app`. See [Apple’s notarization guide](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution).
Use the exported app’s actual path below. The release script validates the stapled ticket, Gatekeeper assessment, signature, architectures, identifier and version. Only the staged release package drops the private flag.

```sh
bash npm/pack.sh --release /path/to/LiveWall.app
pkg=./build/release/rajisded-livewall-1.0.0.tgz
bash Tests/npm.sh "$pkg"
npm publish "$pkg" --access public --dry-run
```

Review the file list and version. When ready, run [npm publish](https://docs.npmjs.com/cli/v11/commands/npm-publish/) and complete npm’s authentication prompt.

```sh
npm publish "$pkg" --access public
npm view @rajisded/livewall version
```

## Install after publication

Run `npx @rajisded/livewall@latest install` and open LiveWall from your home folder’s Applications directory. Grant Screen Recording access when prompted.

To update, quit LiveWall, move the existing app to the Trash and repeat the install command. If you installed the CLI globally, remove it separately with `npm uninstall -g @rajisded/livewall`.

## GitHub Packages

Publishing a GitHub Release with a single `.tgz` package asset triggers [.github/workflows/github-packages.yml](../.github/workflows/github-packages.yml), which publishes that tarball to `https://npm.pkg.github.com` under `@rajisded/livewall` and links it to this repository’s **Packages** section. You can also re-run it manually with `workflow_dispatch`.

