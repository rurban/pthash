PORTNAME=	pthash
DISTVERSION=	2.1.0
CATEGORIES=	devel
MASTER_SITES=	https://github.com/rurban/pthash/releases/download/v${DISTVERSION}/

MAINTAINER=	reini.urban@gmail.com
COMMENT=	Fast and compact minimal perfect hash functions in C++
WWW=		https://github.com/rurban/pthash

LICENSE=	MIT
LICENSE_FILE=	${WRKSRC}/LICENSE

ONLY_FOR_ARCHS=	aarch64 amd64 powerpc64le riscv64
ONLY_FOR_ARCHS_REASON=	needs a 64-bit little-endian CPU

BUILD_DEPENDS=	${LOCALBASE}/include/xxhash.h:devel/xxhash
RUN_DEPENDS=	${LOCALBASE}/include/xxhash.h:devel/xxhash

USES=		compiler:c++17-lang gmake localbase tar:xz

MAKE_ARGS=	CXX="${CXX}" \
		CXXFLAGS="${CXXFLAGS} ${CPPFLAGS} ${LDFLAGS} -std=c++17 -Wno-missing-braces -Wno-unused-function" \
		INCS="${PTHASH_INCS:S|^|-I|}" \
		OPT=
ALL_TARGET=	pthash
TEST_TARGET=	test

PTHASH_INCS=	include external/bits/include \
		external/bits/external/essentials/include \
		external/mm_file/include external/cmd_line_parser/include src

post-extract:
	${RM} -r ${WRKSRC}/external/xxHash

do-install:
	${INSTALL_PROGRAM} ${WRKSRC}/pthash ${STAGEDIR}${PREFIX}/bin
	${INSTALL_MAN} ${WRKSRC}/pthash.1 ${STAGEDIR}${PREFIX}/share/man/man1
	${MKDIR} ${STAGEDIR}${PREFIX}/include/pthash
	cd ${WRKSRC}/include && \
		${COPYTREE_SHARE} . ${STAGEDIR}${PREFIX}/include/pthash "-name *\.hpp"
	${INSTALL_DATA} ${WRKSRC}/external/bits/include/*.hpp \
		${WRKSRC}/external/bits/external/essentials/include/*.hpp \
		${STAGEDIR}${PREFIX}/include/pthash
	cd ${WRKSRC}/external/mm_file/include && \
		${COPYTREE_SHARE} mm_file ${STAGEDIR}${PREFIX}/include/pthash

.include <bsd.port.mk>
