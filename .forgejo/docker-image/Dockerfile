FROM debian:latest AS base

ENV ZIG_VERSION=master
ENV ZIG_PATH=/zig/${ZIG_VERSION}/files

RUN apt update && apt install -y wget xz-utils tree curl build-essential libc6-dev-i386 libpng-dev bison flex

RUN wget https://github.com/marler8997/zigup/releases/download/v2024_05_05/zigup-x86_64-linux.tar.gz && \
    tar xvf zigup-x86_64-linux.tar.gz -C /usr/bin && \
    chmod +x /usr/bin/zigup && \
    zigup $ZIG_VERSION --install-dir /zig && \
    chmod -R a+w ${ZIG_PATH} && \
    rm zigup-x86_64-linux.tar.gz

RUN curl -sS -L https://github.com/wine-mirror/wine/archive/wine-9.21.tar.gz | tar zx -C /opt
RUN mkdir /opt/wine32-build /opt/wine64-build
RUN cd /opt/wine64-build && ../wine-wine-9.21/configure --without-x --without-freetype --enable-win64 && make -j4
RUN cd /opt/wine32-build && ../wine-wine-9.21/configure --without-x --without-freetype --with-wine64=../wine64-build && make -j4 && make install
RUN cd /opt/wine64-build && make install

# Trim GUI-related libraries to reduce final image size because this container doesn't have X integration.
RUN rm -f /usr/local/lib*/wine/mshtml.dll.so /usr/local/lib*/wine/wined3d.dll.so /usr/local/lib*/wine/opengl32.dll.so /usr/local/lib*/wine/msi.dll.so /usr/local/lib*/wine/quartz.dll.so /usr/local/lib*/wine/actxprxy.dll.so /usr/local/lib*/wine/jscript.dll.so /usr/local/lib*/wine/d3d* /usr/local/lib*/wine/ddraw* /usr/local/lib*/wine/dsound*

FROM debian:latest

RUN dpkg --add-architecture i386
RUN apt update && apt install -y nodejs git libpng-dev libc6:i386 && apt-get clean && rm -rf /var/lib/apt/lists/*

COPY --from=base /zig/master/files/lib /lib
COPY --from=base /usr/local /usr/local
COPY --from=base /usr/bin/zig /bin/zig

RUN winecfg

CMD ["sh"]
