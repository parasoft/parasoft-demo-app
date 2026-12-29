# Frontend dependency infrastructure

This directory records and reproduces the third-party browser files shipped in
`src/main/resources/static/lib/`. The application continues to use those checked-in
files. Node and npm are needed only to maintain them, not to build or run the Java
application.

## Setup and synchronization

Use Node.js 22 or later and npm. From the repository root:

```sh
cd frontend-infrastructure
npm ci --ignore-scripts
npm run check-libs
```

`npm ci` installs the exact dependency tree in `package-lock.json`.
`--ignore-scripts` skips dependency lifecycle scripts; this workflow only needs
published distribution files, including for packages with optional native helpers.
The npm scripts in this project are invoked explicitly.

To restore missing or changed library files:

```sh
npm run sync-libs
npm run check-libs
npm test
```

`check-libs` exits with a nonzero status and lists files that differ without
writing any files. Both commands work offline after `npm ci` has installed the
locked packages. `sync-libs` validates every source before writing the library
tree and only writes files whose contents differ. It does not delete
files outside its explicit mapping. Text comparisons account for LF/CRLF checkout
line endings; fonts and images are compared byte-for-byte.

The commands resolve paths relative to the script. For example, this also works
from the repository root:

```sh
node frontend-infrastructure/scripts/sync-libs.js --check
```

## Dependency pins and file mapping

`package.json` pins every direct dependency by exact version or a checked-in
archive. The lockfile pins transitive dependencies and distribution integrity
hashes. The asset allowlist in `scripts/lib-files.json` covers 67 npm-backed
files, including the AngularJS, SerializeJSON, and Orbitron license notices.
All managed third-party files come from npm packages.

`jsdom` is a pinned development dependency used by the form and AngularJS
smoke tests.

### Special handling

- AngularJS core uses the Parasoft build. AngularJS Cookies uses its separate release.
- jQuery's distribution file is copied to the existing `jquery-3.3.1.min.js` URL.
- Font Awesome's font files remain in `lib/fonts/`, matching its CSS references.
- SerializeJSON's npm distribution keeps the existing
  `jquery/jquery.serializejson.min.js` URL. Its MIT notice is shipped alongside it.
- Orbitron's regular 400 and bold 700 normal WOFF2 fonts, with WOFF fallbacks,
  come from the same `@fontsource/orbitron` release. Aerospace's application-owned
  CSS keeps the `Orbitron Regular` and `Orbitron Bold` aliases, but references only
  these local files. Local installed fonts are not selected ahead of the pinned files.
  `700` identifies bold; `normal` identifies the upright style. The OFL-1.1 notice
  is shipped as `fonts/Orbitron-LICENSE.txt`. The npm package version is distinct
  from the upstream font revision recorded in the package's metadata.
- Source maps are shipped with their distributions. Angular Cookies' map needs
  the original `angular-cookies.js` because it does not embed its source text.
- The approver page loads `lib/moment/moment.min.js`. Its source map has no
  embedded source and resolves `../moment.js` to the original source at
  `lib/moment.js`. The file mapping ships that source for browser debugging.
- Swiper's browser bundle and CSS use `swiper.min.js` and `swiper.min.css`.
  The minified bundle requests `swiper-bundle.min.js.map`. The same map is also
  served at the compatibility URLs `swiper.min.js.map` and `swiper.js.map`.
  The map resolves its source to `lib/swiper/0`, which contains the upstream
  `swiper-bundle.js`. Text normalization uses the upstream filename for this
  extensionless alias.
- The STOMP bundle comes from `stomp-websocket`. The similarly named `stompjs`
  package contains different code.
- Both URL-loader files come directly from npm. The application-owned `setLocale`
  configuration in `static/common/js/common.js` adapts `/localize` responses through
  the loader's `$http.transformResponse` option. It retains Angular's default JSON
  parsing and then uses `angular.fromJson(body.data)` to unwrap the serialized
  translation map. This transformation applies only to localization requests and
  preserves the backend response contract; no vendor override is needed.
- `swaggerui/images/swagger-bg.svg` is a project-maintained, edited copy of the
  Swagger logo used by `common/css/pda-swagger-ui.css`. It is outside the npm file
  mapping, so synchronization leaves the existing logo in place.
- `static/favicon.ico` is an application-owned copy of
  `static/common/images/favicon.ico` for browsers that request the default icon
  URL. Keep both copies identical when updating the branding.

`npm test` checks local references in vendor CSS and source maps, including
original sources that are not embedded in a map and their own map references.
It also checks the default favicon against the application icon. These checks
complement dependency integrity checks; they do not replace browser checks of
application behavior, console errors, and resource delivery after an upgrade.
Form tests use the shipped jQuery and SerializeJSON in jsdom to check nested
labels, Chinese text, empty values, checkbox arrays, and approval responses.
The AngularJS smoke test loads the shipped minified scripts in jsdom, boots
AngularJS, and verifies that cookies can be written and read and that translated
text renders.

## Upgrading a dependency

1. Choose and review the upstream release, license, security changes, and browser
   compatibility. Pin the exact version in `package.json`. For the Parasoft
   AngularJS build, follow [the Parasoft AngularJS upgrade procedure](#upgrading-the-parasoft-angularjs-build).
2. Regenerate the lockfile and install the new locked tree:

   ```sh
   npm install --package-lock-only --ignore-scripts
   npm ci --ignore-scripts
   ```

3. Review `scripts/lib-files.json` against the new distribution. Keep the existing
   destination file set and URLs; adjust `source` when an upstream path changes.
   For the URL loader, verify that its `$http` options continue to support the
   application's request-scoped translation-response transform. Keep the npm
   distribution files unmodified.
4. Keep the bundled license notices with their distributions. For Orbitron,
   update both weights together and retain correct font extensions and CSS
   format declarations; never rename WOFF/WOFF2 bytes to a TTF filename.
5. Run `npm run sync-libs`, `npm run check-libs`, and `npm test`. Review the Git diff
   and exercise login, purchaser and approver pages, ordering, Demo Administration,
   translations, messaging, and Swagger UI.
6. Commit `package.json`, `package-lock.json`, any mapping changes, and the
   resulting files under `src/main/resources/static/lib/`.
   Keep `node_modules/` untracked.

### Upgrading the Parasoft AngularJS build

PDA ships a pinned, Parasoft-customized AngularJS archive in `vendor/`.
For an upgrade, obtain the approved distribution files and preserve their
contents when packaging.
The `"angular": "$angular"` override lets Angular Translate share the Parasoft
prerelease because its `^1.8.0` peer dependency excludes prereleases.

1. Copy only `LICENSE.md`, `angular.js`, `angular.min.js`,
   `angular.min.js.map`, `index.js`, and `package.json` into an empty directory.
   Keep the version declared in `package.json`.
2. Run `npm pack --ignore-scripts` from that directory. Move the tarball into
   `vendor/`, point `dependencies.angular` at the new `file:vendor/` path, and
   remove the superseded archive. Keep the override for the prerelease.
3. Regenerate the lockfile and reinstall dependencies as described above. Run
   `npm ls angular` to confirm Angular Translate shares a single installation of
   the Parasoft build. Run the sync and verification steps above, then commit
   the archive, updated dependency pins, and regenerated files together. Record
   the package version and the Node.js and npm versions in the upgrade PR.

#### Repacking the pinned release

Use the approved distribution files for the package version and the tool versions
recorded in the upgrade PR. Compare the SHA-512 `integrity` reported by
`npm pack --ignore-scripts --json` with
`packages["node_modules/angular"].integrity` in `package-lock.json`. The
checked-in archive is the reference for recovering the exact bytes.
