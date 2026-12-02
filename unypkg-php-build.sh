#!/usr/bin/env bash
# shellcheck disable=SC2034,SC2154

pkgname="php"
pkggit="https://github.com/php/php-src.git refs/tags/php-*"
smallver="${UNY_PHP_SERIES:-8.4}"
tag_filter="php-${smallver}[0-9.]*$"
gitdepth="--depth=1"

uny_bdeps=(
    "glibc" "linux-api-headers" "gcc" "pkgconf" "autoconf" "bison"
    "zlib" "bzip2" "gmp" "readline" "gettext"
    "openssl" "re2c" "icu" "curl" "libpng" "libwebp" "libjpeg-turbo"
    "freetype" "libgd" "imagemagick" "pcre2" "libxml2" "libxslt"
    "libexif" "libzip" "oniguruma" "argon2" "sqlite"
)

pkg_prepare_source() {
    cd /uny/sources/php-src || exit 1

    local ext
    for ext in imagick igbinary apcu redis; do
        wget -O "${ext}.tgz" "https://pecl.php.net/get/${ext}"
        mkdir -p "ext/${ext}"
        tar -zxf "${ext}.tgz" --strip-components=1 -C "ext/${ext}/"
        rm -f "${ext}.tgz"
    done

    local libintl_header_dir=(/uny/pkg/glibc/*)
    sed "s|PHP_GETTEXT /usr/local|PHP_GETTEXT ${libintl_header_dir[0]} /usr/local|" -i ext/gettext/config.m4

    cd /uny/sources || exit 1
    mv -v php-src php
    pkg_git_repo_dir="php"
}

pkg_build() {
    export CPPFLAGS="-Dphp_strtolower=zend_str_tolower"

    ./buildconf --force

    local readline_dir=(/uny/pkg/readline/*)
    local bzip2_dir=(/uny/pkg/bzip2/*)
    local argon2_dir=(/uny/pkg/argon2/*)
    local imagick_dir=(/uny/pkg/imagemagick/*)
    local gettext_dir=(/uny/pkg/gettext/*)
    local small_pkgver
    small_pkgver="$(echo "$pkgver" | cut -d. -f1,2)"

    ./configure \
        --prefix=/uny/pkg/"$pkgname"/"$pkgver" \
        --with-config-file-path=/uny/etc/php/"$small_pkgver" \
        --sysconfdir=/uny/etc/php/"$small_pkgver" \
        --enable-fpm \
        --with-fpm-user=unyphp \
        --with-fpm-group=unyweb \
        --with-gettext="${gettext_dir[0]}" \
        --with-readline="${readline_dir[0]}" \
        --disable-cgi \
        --disable-phpdbg \
        --enable-sockets \
        --with-sqlite3 \
        --with-pdo-sqlite \
        --enable-igbinary \
        --enable-apcu \
        --enable-apcu-igbinary \
        --with-mysqli=mysqlnd \
        --with-mysql-sock=/run/mysqld/mysqld.sock \
        --with-pdo-mysql \
        --enable-ctype \
        --with-openssl \
        --with-curl \
        --enable-exif \
        --enable-mbstring \
        --with-zip \
        --with-bz2="${bzip2_dir[0]}" \
        --enable-bcmath \
        --with-jpeg \
        --with-webp \
        --enable-intl \
        --enable-pcntl \
        --with-gmp \
        --with-password-argon2="${argon2_dir[0]}" \
        --with-zlib \
        --with-freetype \
        --enable-soap \
        --enable-gd \
        --with-imagick="${imagick_dir[0]}" \
        --enable-redis=shared \
        --enable-redis-igbinary \
        --enable-opcache

    make -j"$(nproc)"
    make install

    install -D -m644 sapi/fpm/php-fpm.service /uny/pkg/"$pkgname"/"$pkgver"/etc/php-fpm.service
    cp -a php.ini* /uny/pkg/"$pkgname"/"$pkgver"/etc/
    if [[ -d /uny/etc/php/"$small_pkgver" ]]; then
        cp -an /uny/etc/php/"$small_pkgver"/. /uny/pkg/"$pkgname"/"$pkgver"/etc/
    fi
}
