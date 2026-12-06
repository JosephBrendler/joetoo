# joetoo-kwin — Gentoo packaging design decisions

<!-- Copyright 2026 Joseph Brendler; proposed maintainer record; review before committing. -->

**Package:** `dev-util/joetoo-kwin`
**Initial release:** `0.1.0`
**Established:** 2026-12-06
**Status:** Accepted packaging direction; first production build and installed-package QA pending.

## Purpose and ownership

This is a living maintainer record for the Gentoo ebuild, intended to reside at
`joetoo/dev-util/joetoo-kwin/files/design_decisions.md`. Record why packaging
choices were made, their limitations, evidence and conditions for reconsideration.
Do not duplicate the application's architecture or detailed runtime contracts.
The application design and development evidence remain in `joetoo-ai`, and the
published application sources remain in `joetoo-upstream`. This file is for
packaging maintainers; it need not be installed by the ebuild.

The decisions below concern the first package candidate. They do not constitute
production installation acceptance. Append dated decisions or superseding
entries as the package evolves; distinguish a proposed change from an accepted
one and preserve the reason for changing policy.

## PD-01 — Package identity, source and slot

**Decision (2026-12-06):** Use EAPI 8, `SLOT="0"`, the existing Joetoo source
archive convention, and `inherit joetoo_license` with an explicit call to
`joetoo_license_src_install` in `src_install()`. The accepted source license is
GPL-3.0-or-later (`LICENSE="GPL-3+"` in Gentoo). The archive unpacks into an
unversioned `joetoo-kwin/` directory; `S="${WORKDIR%/}/${PN}"` reflects this.

**Rationale:** All application releases replace one another and install to the
same paths. Parallel installation is not supported. Do not derive the slot from
`PV`, `PVR` or a major/minor version: ordinary upgrades do not require a slot
change. KWin dependency slot/subslot tracking is a separate concern. Install
all applicable license texts included in the source archive using the existing
license eclass rather than inventing another one.

**Revisit if:** A genuine parallel-installable package or separately versioned
public ABI is introduced. A major version upgrade alone is not such a reason.

## PD-02 — Native builds, SDK provenance and source-only policy

**Decision (2026-12-06):** Build the mandatory Wayland KWin effect and one common
XCB helper from source. The default-on `x11` USE flag controls only the optional
separate native-X11 effect. XWayland support and the common helper are not
conditional on `x11`. Configure the two native variants in separate build
directories; the Wayland configuration owns the common helper. Use the installed
KWin/KWinX11 SDK automatically, with the approved minimum 6.7.6 dependency and
appropriate slot-operator dependencies rather than an exact permanent pin.
Capture the selected SDK version and full Gentoo CPV from the build dependency
root in the generated per-variant build-info records. Build settings and native
installation paths must be verified in the Portage image; a record match is not
proof of ABI compatibility.

**Rationale:** Each host must build native components against its own SDK;
KWin API/ABI changes may require recompilation even when its slot/subslot does
not change. Do not distribute or select prebuilt joetoo-kwin binpkgs for normal
installation. Use both Portage `--usepkg-exclude` and `--buildpkg-exclude` for
`dev-util/joetoo-kwin` in the fleet's `EMERGE_DEFAULT_OPTS`. These are distinct
selection and generation policies. The ebuild's `MERGE_TYPE` checks are early
and final rejection guards, not a way to make the resolver automatically choose
source. Normal source merges with `FEATURES=buildpkg` require the generation
exclusion separately; Portage backup features can be exceptions. Rebuild from
source after KWin changes; automatic rebuild for all same-subslot changes is
not yet established.

**Revisit if:** KWin upgrades, especially 6.8, require source/API adaptations,
or an adequately verified automated rebuild policy becomes available. Verify
native helper location, effect namespaces, records, resolver and binpkg policy
as part of production QA. No 6.8 compatibility is claimed yet.

## PD-03 — Feature dependency policy

**Decision (2026-12-06):** Default-on feature flags for `ssh`, `konsole`, `sftp`,
`dolphin`, `rdp`, `sdl-freerdp`, `vnc`, `tigervnc`, and `x11`. Retain the nested
client-group `REQUIRED_USE` constraints for the supported remote protocols.
Konsole and Dolphin dependencies are independently selectable because they also
support local recipes. VNC requires OpenSSH independently of the `ssh` flag.
The Joetoo script header also depends on OpenSSH; disabling a feature flag does
not necessarily remove a shared dependency. Do not require FreeRDP OpenH264.
Keep the selector and all private validators installed even when optional client
dependencies are disabled; the flags select dependencies, not compile-time
removal of application features. Keep metadata descriptions aligned with IUSE.

**Revisit if:** New supported clients are implemented, dependencies change or
native-X11 support becomes obsolete. Do not advertise unimplemented clients.

## PD-04 — Python implementation selection

**Decision (2026-12-06):** Retain `python-r1` for 0.1.0 with
`PYTHON_COMPAT=( python3_{13,14} )`, `${PYTHON_DEPS}`,
`${PYTHON_REQUIRED_USE}` and `${PYTHON_USEDEP}` for the dbus-python and pygobject
runtime dependencies. Preserve generic `python3` invocations and existing
upstream shebangs. Do not modify the accepted 0.1.0 archive to select Python.

**Rationale:** The broker and private helpers are installed as Python source;
they run independently of the C++ effect and XCB helper. The native components
do not embed Python. There is no native libpython ABI-selection issue here.
The fleet currently enables both Python 3.13 and 3.14 through its common
`package.use` policy, and the default interpreter on the tested host is 3.14.
This permits a simple initial delivery without package-time source rewrites.

**Known limitation:** `python-r1` makes binding dependencies available for
selected `PYTHON_TARGETS`; it does not guarantee that generic `python3` resolves
to one of those targets. The runtime default must be a supported interpreter
with the required bindings. This is a documented release assumption, not a
universal guarantee. Verify with ordinary-user isolated imports at installed QA
and following interpreter migrations:

```bash
python3 --version
python3 -I -c 'import dbus; from gi.repository import GLib'

# End of commands

```

**Evidence (maintainer, 2026-12-06, gmki91, before package installation):**

- `portageq envvar PYTHON_TARGETS PYTHON_SINGLE_TARGET` returned
  `python3_14 python3_13` and `python3_14`, respectively.
- Installed `dev-python/dbus-python-1.5.0` and
  `dev-python/pygobject-3.58.0` both enabled Python 3.13 and 3.14.
- Isolated imports of `dbus` and `gi.repository.GLib` passed for `python3`
  (3.14.10), `python3.13` (3.13.18) and `python3.14` (3.14.10).
- This demonstrates binding availability on gmki91, not application
  compatibility on every host or full installed-path runtime QA.

**Alternative (deferred, candidate for 0.1.1 maintenance):** Gentoo's
`python-single-r1` selects exactly one compatible implementation per package.
Other versions may remain installed and supported by other packages. Adoption
would require consistently using the selected interpreter for the installed
broker and explicit helper invocations, e.g. eclass-assisted shebang preparation
and a selected interpreter setting. Merely changing the eclass does not change
what generic `python3` resolves to. Do not hard-code Python 3.14 in upstream
source. Reconsider when a migration or broader deployment justifies removing
the system-default assumption; qualify actual supported implementations first.

**Python 3.15:** `pkgcheck scan` on 2026-12-06 reported `PythonCompatUpdate` for
`python3_15`. Treat this as an informational compatibility suggestion, not
proof of application support. Retain 3.13/3.14 for the initial candidate;
qualify 3.15 before extending `PYTHON_COMPAT`.

References: [Gentoo Python eclass selection](https://projects.gentoo.org/python/guide/eclass.html),
[python-r1](https://devmanual.gentoo.org/eclass-reference/python-r1.eclass/),
[python-single-r1](https://devmanual.gentoo.org/eclass-reference/python-single-r1.eclass/).

## PD-05 — Python bytecode precompilation and runtime permissions

**Decision (2026-12-06):** Do not precompile or distribute `.pyc` files in 0.1.0.
Install the source modules together in root-owned `/usr/libexec/joetoo-kwin/`.
Python compiles source to bytecode in memory as needed; an ordinary user's
inability to write optional `__pycache__` files does not prevent execution.
Top-level scripts are not normally cached by direct execution. Do not grant
ordinary users write permission to installed application code or directories.

**Rationale:** Bytecode precompilation can reduce the cost of repeated module
imports, but adds interpreter-specific generated files to the package image.
It is not needed for correctness. Keep the initial packaging simple and retain
the trusted root-owned runtime tree.

**Revisit if:** Measured application startup or repeated helper-invocation latency
establishes that bytecode compilation is a meaningful cost. If adopted, use
standard Gentoo/Python facilities, generate caches for the appropriate supported
interpreter(s) in the staged image, account for cache ownership and package
upgrades/removal, and verify actual benefit. Do not write generated files into
user HOME as an installer side effect.

Reference: [Python programming FAQ](https://docs.python.org/3/faq/programming.html).

## PD-06 — Curated runtime file modes and installation boundary

**Decision (2026-12-06):** The flat curated `libexec/` directory is installed in
full, preserving each regular source file's mode using `stat`, `doins` and
`fperms` on the destination under the package image. The destination is
`/usr/libexec/${PN}/${file##*/}` (image-relative for `fperms`), not the source
file. This avoids a duplicated source inventory or mutable `insopts` settings.
Install root-owned application files; preserve modes, not archive user/group
ownership. The ordinary installed directory mode is 0755. A future directory
hierarchy or unusual file type/mode requires review rather than silently
extending this flat-directory policy.

**Evidence:** The published `tarup` source uses `cp -a` to stage the sources
and GNU tar with `-c -v -j -p -f` to create the archive. Tar records the staged
modes; `-p` primarily affects extraction. The maintainer's actual
`tar -tvjf` listing on 2026-12-06 confirmed 21 private files: the broker
`joetoo-kwind` at 0755 and the other 20 files at 0644. Verify the same intended
modes and root ownership in `${ED}` after Portage installation.

**Service/configuration:** Install the OpenRC user service into
`/etc/user/init.d/` and global service configuration into `/etc/conf.d/`.
Use the standard `doconfd` helper for the latter (pkgcheck identified deprecated
`insinto /etc/conf.d` on 2026-12-06; correction pending confirmation). Optional
administrator/account overrides and launch examples are inactive data. No
implicit user HOME writes, service start/enable, profile selection or effect
activation. Follow the agreed installed documentation and license inventory.

## PD-07 — Initial QA and release evolution

**Decision (2026-12-06):** First establish a working 0.1.0 source-built production
package. The initial candidate is unkeyworded until appropriate native testing;
any local keyword override should be limited to the exact test version and
repository. A packaging checkpoint commit is not production acceptance.

**Evidence to date:** `pkgdev manifest` fetched the published source archive
(HTTP 200, 351349 bytes) and generated the package Manifest on 2026-12-06.
The accepted archive SHA-256 is
`a2638067d3244da24709377ede6c4798fb69b78fde9d442d21a56556bf12dc87`;
compare the downloaded distfile with this accepted identity before building.
The reported manifest-generation output itself does not display that SHA-256.
Initial `pkgcheck scan` reported only `DeprecatedInsinto` and
`PythonCompatUpdate` in the supplied output; final scan and runtime QA remain
pending. Resolve dependency/USE policy, inspect the staged image and generated
native records, and test the installed application on native Wayland/XWayland
and supported legacy X11, including broker/service lifecycle and installed-path
isolation. Source-tree and POC tests do not substitute for these checks.

**Evolution:**

- `0.1.0`: first accepted production package and Step 1.9 completion.
- `0.1.0-r1` or later revisions: packaging-only changes if needed after release.
- `0.1.1`: bounded maintenance and compatibility improvements as justified,
  including Python interpreter-selection and newer Python/KWin qualification
  where appropriate. Bytecode caching remains a measured-need optimization.
- `0.2.0`: substantial Version 2 feature work, not a prerequisite for routine
  maintenance releases.

Step 1.9 remains active in `joetoo-ai` until production acceptance. Record the
production evidence, archive `task_1.9/` to `archive/task_step1.9/`, repair and
verify affected documentation links, then complete the final signed checkpoint,
PR and merge. Do not initiate that archival/merge solely because the source
publication or initial ebuild checkpoint has succeeded.
