# Copyright 2024-2026 Joseph Brendler
# Distributed under the terms of the GNU General Public License v2
# NO WARRANTY
#
# DRAFT for maintainer review; not tested with Portage

EAPI=8
inherit joetoo_license

DESCRIPTION="joetoo tools to install from liveCD and configure new joetoo systems"
HOMEPAGE="https://github.com/joetoo"
# script headers are not fetched here: script_header_joetoo (RDEPEND) installs them,
#   and jb-mksys downloads its own copies when it runs on a livecd
SRC_URI="https://raw.githubusercontent.com/JosephBrendler/joetoo-upstream/master/${CATEGORY}/${P}.tbz2"

S="${WORKDIR%/}/${PN}"

LICENSE="GPL-3+"

SLOT="0"

KEYWORDS="~amd64"

#IUSE=""
#REQUIRED_USE=""

RESTRICT="mirror"

RDEPEND="
	app-arch/tar
	dev-libs/openssl
	dev-util/joetoolkit
	dev-util/script_header_joetoo[extended]
	net-misc/curl
	net-misc/rsync
	net-misc/wget
	sys-apps/coreutils
	sys-apps/util-linux
	sys-apps/grep
	sys-apps/portage
"

src_install() {
	local target="/${PN}"
	local x name

	echo "BUILD=${PVR}" > "${T}/BUILD" || die "failed to create BUILD"
	echo "BPN=${PN}" > "${T}/BPN" || die "failed to create BPN"
	insinto "${target}"
	doins "${T}/BUILD" "${T}/BPN"

	# copy with cp to keep each file's mode; doins -r would clear every x bit
	for x in "${S}"/*; do
		name="${x##*/}"
		# superseded scripts are kept in the source tree only
		[[ "${name}" == "archive" ]] && continue
		# joetoo_license.eclass installs these
		[[ "${name}" == LICENSE* ]] && continue
		cp -R --preserve=mode "${x}" "${ED}${target}/" || die "failed to install ${name}"
		elog "installed ${name} in ${target}"
	done

	# run eclass joetoo_license code
	joetoo_license_src_install
}

pkg_postinst() {
	elog "${P} installed"
	elog ""
	elog " 0.0.27 installs the current finalize-chroot-sys and script headers in the new system"
	elog " 0.0.27-r1 does it more efficiently"
	elog ""
	elog "Thank you for using ${PN}"
}
