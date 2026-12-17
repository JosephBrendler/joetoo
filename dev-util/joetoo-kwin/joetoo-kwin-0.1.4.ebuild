# Copyright 2026 Joseph Brendler
# Distributed under the terms of the GNU General Public License v2

EAPI=8

PYTHON_COMPAT=( python3_{13,14} )

# Notes on eclasses inherited here -
# cmake provides functions for preparing, configuring, compiling and
#   installing CMake-based software while honoring Portage build settings.
#   https://devmanual.gentoo.org/eclass-reference/cmake.eclass/
#
# python-r1 generates Python implementation USE flags, interpreter and
#   module dependencies, and functions for managing multiple Python targets.
#   https://devmanual.gentoo.org/eclass-reference/python-r1.eclass/
#
# Python implementation policy for joetoo-kwin 0.1.0:
#   The Python broker and private helper modules are installed as source.
#   They execute independently of the native C++ KWin effects and helper;
#   the native components do not embed or link against a Python interpreter.
#   Retain python-r1 and generic python3 invocations for this release.
#   The joetoo fleet currently enables Python 3.13 and 3.14 targets;
#   verify that the default interpreter can import dbus and gi.repository.GLib
#   during production package QA and following Python interpreter migrations.
#
# Alternative Python implementation policy (future maintenance):
#   Gentoo recommends python-single-r1 for applications that need only one
#   selected Python implementation, particularly mixed-language applications.
#   It generates PYTHON_SINGLE_TARGET USE flags and dependencies for exactly
#   one selected implementation, while allowing multiple compatible versions.
#   Applications embedding Python may also require this model to maintain
#   compatibility with the selected libpython and its extension modules.
#   Adopting this model here would require adapting Python shebangs and
#   explicit python3 invocations to consistently use the selected interpreter
#   (EPYTHON), rather than following the system default at runtime.
#   https://projects.gentoo.org/python/guide/eclass.html
#   https://devmanual.gentoo.org/eclass-reference/python-single-r1.eclass/
#
# joetoo_license provides joetoo_license_src_install() to install the
#   package's root LICENSE and accompanying SPDX license texts.

inherit cmake python-r1 joetoo_license

DESCRIPTION="Managed KDE KWin desktop layouts and local and remote application windows"
HOMEPAGE="https://github.com/JosephBrendler/joetoo-upstream/tree/master/dev-util/joetoo-kwin"
SRC_URI="https://raw.githubusercontent.com/JosephBrendler/joetoo-upstream/master/${CATEGORY}/${PN}-${PV}.tbz2"

S="${WORKDIR%/}/${PN}"
CMAKE_USE_DIR="${S}/native/managed-close"

LICENSE="GPL-3+"
# slot 0 so portage will know only one version of this package should be installed
# (this does not need to change with version upgrades)
SLOT="0"

# Initial packaging candidate: keyword after installed-package validation
KEYWORDS=""
IUSE="+ssh +konsole +sftp +dolphin +rdp +sdl-freerdp +vnc +tigervnc +x11 debug-tools"

# The archive intentionally excludes the development regression suites
RESTRICT="mirror test"
# The initial version of this package supports only one client of each of these capability types
REQUIRED_USE="
	${PYTHON_REQUIRED_USE}
	ssh? ( || ( konsole ) )
	sftp? ( || ( dolphin ) )
	rdp? ( || ( sdl-freerdp ) )
	vnc? ( || ( tigervnc ) )
"

# Both effect variants use the installed KWin SDK; x11 controls only the
# separate native-X11 compositor effect, not XWayland client support
# Maintainer ebuild educational note:
# The distinction between DEPEND and BDEPEND/RDEPEND is particularly useful when building
# compiled applications - Dependency Roles (EAPI 8):
#
# Variable | Purpose (EAPI 8)              | Examples in this ebuild
# ---------+-------------------------------+------------------------
# DEPEND   | Target libs, headers & SDKs   | KWin, Qt6, XCB
# RDEPEND  | interpreters, Runtime libs,   | Python, D-Bus, Konsole,
#          |   tools & services            |   Dolphin, VNC/RDP viewers
# BDEPEND  | Build-host executables        | CMake, pkg-config, qlist
# The distinction between DEPEND and BDEPEND is especially important for cross-compilation:
# the compiler must link against target-system libraries, while the build tools must execute
# on the build host; in this particular ebuild, all the directly listed compile-time
# dependencies are also required at runtime
# So, DEPEND="..."; RDEPEND="${DEPEND} ..." avoids duplicating the shared dependencies while
# accurately identifying which ones are necessary to build the native components
DEPEND="
	>=kde-plasma/kwin-6.7.6:6=
	dev-qt/qtbase:6=[dbus,gui,widgets]
	x11-libs/libxcb:=
	x11? ( >=kde-plasma/kwin-x11-6.7.6:6= )
"
# Konsole and Dolphin, unlike RDP and VNC viewers, both also support local application recipes;
# consequently, make their dependencies independently selectable rather than nest them inside the
# remote protocol conditionals
# VNC requires OpenSSH independently of the ssh flag because this VNC implementation establishes
# an SSH tunnel. Also, script_header_joetoo already depends on OpenSSH, so disabling the ssh flag
# will not remove ssh from the system
RDEPEND="
	${DEPEND}
	${PYTHON_DEPS}
	dev-python/dbus-python[${PYTHON_USEDEP}]
	dev-python/pygobject[${PYTHON_USEDEP}]
	>=dev-util/script_header_joetoo-1.0.14[extended]
	app-admin/eselect
	app-misc/jq
	app-portage/portage-utils
	app-shells/bash
	dev-qt/qttools:6[qdbus]
	kde-plasma/kglobalacceld:6
	sys-apps/coreutils
	sys-apps/dbus
	sys-apps/openrc
	sys-apps/util-linux
	x11-base/xwayland
	konsole? ( kde-apps/konsole:6 )
	dolphin? ( kde-apps/dolphin:6 )
	ssh? ( net-misc/openssh )
	sftp? ( kde-apps/kio-extras[sftp] )
	rdp? ( sdl-freerdp? ( >=net-misc/freerdp-3.32.1[client,sdl] ) )
	vnc? (
		net-misc/openssh
		tigervnc? ( net-misc/tigervnc[viewer] )
	)
"
BDEPEND="
	>=dev-build/cmake-3.25
	>=kde-frameworks/extra-cmake-modules-6.0
	app-portage/portage-utils
	virtual/pkgconfig
"

# Do not install an existing binary package or run a binary-only build
# For normal source merges also exclude this package from automatic binpkg
# generation in Portage policy (--buildpkg-exclude); MERGE_TYPE alone does
# not distinguish a source merge with FEATURES=buildpkg enabled
pkg_pretend() {
	case ${MERGE_TYPE} in
		binary|buildonly) die "${PN} must be built from source for the local KWin SDK" ;;
	esac
}

pkg_preinst() {
	# this is redundant, defensive programming - pkg_pretend should have already handled this
	# (technically, _pretend is a sanity check whereas in _preinst this is a guard)
	[[ ${MERGE_TYPE} != binary ]] || die "Refusing binary installation of ${PN}"
}

src_prepare() {
	local BUILD_DIR="${WORKDIR}/${P}-wayland"
	cmake_src_prepare
}

# Configure one SDK variant in its own build directory. Query the dependency
# root, not the live compositor or the build host's unrelated package database
configure_native() {
	local variant=$1 atom=$2 legacy=$3
	local BUILD_DIR="${WORKDIR}/${P}-${variant}"
	local cpv

	# Query the target dependency root for the installed SDK's full
	# category/package-version-revision (cpv), without color codes
	# -I  ---- List installed package names rather than installed files
	# -v  ---- Include package version
	# -e  ---- Require exact package-name match
	# -C  ---- Suppress color
	# --root - Select the root containing the installed package database
	einfo "Selecting installed ${atom} SDK in ${SYSROOT:-/}"
	cpv=$(qlist -IveC --root "${SYSROOT:-/}" "${atom}") || die "Cannot query ${atom}"
	# Require one matching cpv; reject empty, unrelated or multiline
	# results that cannot identify a single installed SDK package
	[[ ${cpv} == "${atom}-"* && ${cpv} != *$'\n'* ]] || die "Expected one full CPV for ${atom}: ${cpv}"
	elog "Building ${variant} against ${cpv}"

	# create array w/ -D (define) flag entries to be used by cmake.eclass cmake_src_configure
	local mycmakeargs=(
		-DJOETOO_KWIN_X11="${legacy}"
		-DJOETOO_KWIN_X11_BUILD_HELPER=OFF
		-DJOETOO_KWIN_SDK_VERSION=AUTO
		-DJOETOO_KWIN_PACKAGE="${cpv}"
		-DKDE_INSTALL_USE_QT_SYS_PATHS=ON
		-DKDE_INSTALL_LIBDIR="$(get_libdir)"
		-DKDE_INSTALL_LIBEXECDIR="${EPREFIX}/usr/libexec"
	)
	cmake_src_configure
}

src_configure() {
	# The Wayland configuration always produces the one shared XCB helper
	configure_native wayland kde-plasma/kwin OFF
	if use x11; then
		configure_native x11 kde-plasma/kwin-x11 ON
	fi
}

src_compile() {
	local BUILD_DIR="${WORKDIR}/${P}-wayland"
	cmake_src_compile
	if use x11; then
		BUILD_DIR="${WORKDIR}/${P}-x11"
		cmake_src_compile
	fi
}

src_install() {
	local file perms
	local -a file_list
	# CMake owns the effect and helper installation paths and SDK records
	# Avoid the cmake_src_install documentation step: install our docs once,
	# explicitly, from the source root after installing both native variants
	local BUILD_DIR="${WORKDIR}/${P}-wayland"
	DESTDIR="${D}" cmake_build install
	if use x11; then
		BUILD_DIR="${WORKDIR}/${P}-x11"
		DESTDIR="${D}" cmake_build install
	fi

	cd "${S}" || die
	einfo "Installing ${PN} CLI and private runtime helpers"
	dobin joetoo-kwin || die "failed to install joetoo-kwin"
	# Optional diagnostic command reference; not a runtime dependency
	if use debug-tools; then
		einfo "Installing optional D-Bus diagnostic reference"
		dobin tools/joetoo-kwin-dbus-tools || die "failed to install joetoo-kwin-dbus-tools"
	fi
	insinto "/usr/libexec/${PN}"
	# Keep all sibling modules together, including validators for disabled
	# optional backends: the broker and CLI still import these modules
	insinto "/usr/libexec/${PN}"
	# Install curated private runtime files, preserving their source modes;
	# this works because joetoolkit tarup uses -a and -p in these --
	#   cp -a "${SOURCE_DIR}" "${STAGING_DIR%/}/"
	#   _tar_args=( -c -v -j -p -f "$output_tarball_filename" -C "$STAGING_DIR" )
	for file in libexec/*; do
		perms=$(stat -c '%a' -- "$file") || die "failed to get perms for $file"
		doins "$file" || die "failed to install $file"
		fperms "$perms" "/usr/libexec/${PN}/${file##*/}" ||
			die "failed to set perms for $file"
	done

	einfo "Installing OpenRC user service and global service configuration"
	exeinto /etc/user/init.d
	doexe user-init.d/joetoo-kwind || die "failed to install user-init.d/joetoo-kwind"
	doconfd conf.d/joetoo-kwind || die "failed to install conf.d/joetoo-kwind"

	einfo "Installing resident script, templates and inactive configuration examples"
	insinto "/usr/share/${PN}"
	# generate the package-owned BUILD file from the complete version/revision;
	# keep it outside /etc and out of the upstream source archive
	printf 'BUILD="%s"\n' "${PVR}" > "${T}/BUILD" || die "failed to generate BUILD"
	doins "${T}/BUILD" || die "failed to install BUILD"
	# create one lists of files to install in this directory
	file_list=(
		joetoo-kwin-resident.js
		joetoo-kwin-per-run-template.conf
		joetoo-kwin-template.conf
		README_joetoo_kwin_launch_conf.md
		README_joetoo_kwin_templates_conf.md
	)
	# install the actual resident script
	for file in "${file_list[@]}"; do doins "$file" || die "failed to install $file"; done
	# Install Gentoo-specific user configuration instructions
	doins "${FILESDIR}/README_user_configuration" || \
		die "failed to install README_user_configuration"
	# Example service and launch configuration files are data only. Never
	# create a user's active configuration or activate a default launch plan
	insinto "/usr/share/${PN}/conf.d"
	file_list=(
		conf.d/joetoo-kwind
		conf.d/README_global_joetoo_kwind_conf.md
	)
	for file in "${file_list[@]}"; do doins "$file" || die "failed to install $file"; done
	insinto "/usr/share/${PN}/user-conf.d"
	file_list=(
		user-conf.d/joetoo-kwind
		user-conf.d/README_system_user_joetoo_kwind_conf.md
	)
	for file in "${file_list[@]}"; do doins "$file" || die "failed to install $file"; done
	insinto "/usr/share/${PN}/account-conf.d"
	file_list=(
		account-conf.d/joetoo-kwind
		account-conf.d/README_account_joetoo_kwind_conf.md
	)
	for file in "${file_list[@]}"; do doins "$file" || die "failed to install $file"; done
	insinto "/usr/share/${PN}/config-examples/system"
	file_list=(
		config-examples/system/defaults.conf
		config-examples/system/README_system_defaults_conf.md
	)
	for file in "${file_list[@]}"; do doins "$file" || die "failed to install $file"; done
	# Install inactive Plasma lifecycle examples for explicit per-account use.
	# Preserve executable permission on the shutdown script; never activate
	# these examples or copy them into a user's home directory.
	insinto "/usr/share/${PN}/config-examples/plasma"
	file_list=(
		config-examples/plasma/README_plasma_lifecycle.md
		config-examples/plasma/joetoo-kwind.desktop
		config-examples/plasma/joetoo-kwind.shutdown
	)
	for file in "${file_list[@]}"; do doins "$file" || die "failed to install $file"; done
	fperms 0755 "/usr/share/${PN}/config-examples/plasma/joetoo-kwind.shutdown"

	insinto "/usr/share/${PN}/config-examples/user"
	file_list=(
		config-examples/user/defaults.conf
		config-examples/user/README_user_defaults_conf.md
	)
	for file in "${file_list[@]}"; do doins "$file" || die "failed to install $file"; done
	insinto "/usr/share/${PN}/eselect"
	file_list=(eselect/README_eselect_configs_conf.md)
	for file in "${file_list[@]}"; do doins "$file" || die "failed to install $file"; done
	insinto /usr/share/eselect/modules
	file_list=(eselect/joetoo-kwin.eselect)
	for file in "${file_list[@]}"; do doins "$file" || die "failed to install $file"; done

	einfo "Installing documentation and licenses"
	# Retain the manual hierarchy and provide the documented root-level
	# reference path without duplicating the manual or compressing its target
	docompress -x "/usr/share/doc/${PF}"
	dodoc README.md || die "failed to install README.md"
	dodoc ARCHITECTURE.md || die "failed to install ARCHITECTURE.md"
	docinto docs
	dodoc docs/configuration-reference.md || \
		die "failed to install docs/configuration-reference.md"
	dodoc docs/joetoo-kwin_user_manual.md || \
		die "failed to install docs/joetoo-kwin_user_manual.md"
	docinto native/managed-close
	dodoc native/managed-close/README.md || \
		die "failed to install native/managed-close/README.md"
	dosym docs/configuration-reference.md "/usr/share/doc/${PF}/configuration-reference.md"
	joetoo_license_src_install
}

pkg_postinst() {
	elog "${PF} installed; no user services or config files have been activated."
	elog "The ebuild does not create or modify files in users' HOME directories."
	elog ""
	elog "version 0.1.0 was the first official release"
	elog "0.1.1 is a bugfix and adds -z option"
	elog "0.1.2 applies B2, C, D, E corrections"
	elog "0.1.3 provides bugfixes and -V version reporting"
	elog "0.1.3-r1 clarifies post-installation configuration instructions"
	elog "0.1.4 corrects IPC, placement, diagnostic routing and resource handling"
	elog ""
	elog "Read /usr/share/doc/${PF}/docs/joetoo-kwin_user_manual.md"
	elog "Templates and inactive examples: /usr/share/${PN}/"
	elog ""
	elog "MANDATORY USER CONFIGURATION:"
	elog "1. Configure a valid launch plan"
	elog "2. Configure the OpenRC user environment allowlist"
	elog ""
	elog "OPTIONAL USER AUTOSTART/STOP CONFIGURATION:"
	elog "1. Configure automatic startup of the OpenRC-supervised broker"
	elog "2. Configure automatic shutdown of the OpenRC-supervised broker:"
	elog ""
	elog "To get instructions and copy/paste commands for both mandatory and"
	elog "optional configuration, run this in your terminal -->"
	elog ""
	elog "  cat /usr/share/${PN}/README_user_configuration"
	elog ""
	elog "If XDG_CONFIG_HOME is set to a different absolute path, use that path."
	elog "For additional Plasma lifecycle configuration details, see:"
	elog "  /usr/share/${PN}/config-examples/plasma/README_plasma_lifecycle.md"
	elog ""
	elog "OPTIONAL USER MANUAL BROKER STARTUP AND VERIFICATION:"
	elog ""
	elog "Verify that the default Python 3 interpreter provides the required bindings:"
	elog "  python3 -I -c 'import dbus; from gi.repository import GLib'"
	elog "If imports fail, check PYTHON_TARGETS for ${CATEGORY}/${PN},"
	elog "dev-python/dbus-python and dev-python/pygobject against python3 --version."
	elog ""
	elog "After completing the mandatory user configuration, start the broker"
	elog "explicitly from your graphical session without logging out:"
	elog "  rc-service -U joetoo-kwind start"
	elog ""
	elog "Verify that the OpenRC-supervised broker is running:"
	elog "  rc-service -U joetoo-kwind status"
	elog ""
	elog "To stop the broker manually from your graphical session:"
	elog "  rc-service -U joetoo-kwind stop"
	elog ""
	elog "PACKAGE MAINTENANCE:"
	elog ""
	elog "Rebuild ${PN} from source after changing either installed KWin SDK."
	elog ""
	elog "Exclude ${CATEGORY}/${PN} from Portage binpkg use and generation by"
	elog "adding it to \$use_pkg_exclude_list and \$build_pkg_exclude_list,"
	elog "which form the --usepkg-exclude= and --buildpkg-exclude= lists in"
	elog "/etc/portage/make.conf EMERGE_DEFAULT_OPTS="
	elog ""
	if use debug-tools; then
		elog "Optional D-Bus diagnostic command reference:"
		elog "  joetoo-kwin-dbus-tools"
		elog ""
	fi
	elog "This software is evolving; please report bugs to the maintainer."
	elog "Thank you for using ${CATEGORY}/${PN}"
}
