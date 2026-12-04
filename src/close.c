/**
 *  Copyright (C) 2023 Masatoshi Fukunaga
 *
 *  Permission is hereby granted, free of charge, to any person obtaining a
 *  copy of this software and associated documentation files (the "Software"),
 *  to deal in the Software without restriction, including without limitation
 *  the rights to use, copy, modify, merge, publish, distribute, sublicense,
 *  and/or sell copies of the Software, and to permit persons to whom the
 *  Software is furnished to do so, subject to the following conditions:
 *
 *  The above copyright notice and this permission notice shall be included in
 *  all copies or substantial portions of the Software.
 *
 *  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
 *  IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
 *  FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.  IN NO EVENT SHALL
 *  THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
 *  LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
 *  FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER
 *  DEALINGS IN THE SOFTWARE.
 */
// depend
#include "lua_errno.h"
// lua
#include <lauxlib.h>
#include <lualib.h>
// system
#include <errno.h>
#include <stdio.h>
#include <unistd.h>

// the descriptor field of FILE, where the C library exposes it
#if defined(__GLIBC__)
# define FILE_FD(fp) ((fp)->_fileno)
#elif defined(__APPLE__) || defined(__FreeBSD__)
# define FILE_FD(fp) ((fp)->_file)
#endif

// returns NULL if the file handle is closed
static inline FILE *checkfile(lua_State *L, int idx)
{
#if LUA_VERSION_NUM >= 502
    // a closed stream keeps the pointer to the freed FILE and has no closef
    luaL_Stream *stream =
        (luaL_Stream *)luaL_checkudata(L, idx, LUA_FILEHANDLE);
    return stream->closef ? stream->f : NULL;
#else
    return *(FILE **)luaL_checkudata(L, idx, LUA_FILEHANDLE);
#endif
}

static int close_lua(lua_State *L)
{
    FILE *fp = NULL;
    int fd   = -1;
    int rc   = 0;

    if (lua_isnumber(L, 1)) {
        fd = luaL_checkinteger(L, 1);
    } else if ((fp = checkfile(L, 1))) {
#if defined(FILE_FD)
        fd = fileno(fp);
#else
        // the descriptor cannot be detached from the FILE
        lua_pushboolean(L, 0);
        lua_errno_new(L, ENOTSUP, "close");
        return 2;
#endif
    }

    rc = close(fd);
#if defined(FILE_FD)
    if (fp) {
        // keep the file handle open while its I/O fails as if the descriptor
        // was closed externally, and prevent fclose() from closing the number
        // after another file reuses it. -1 is not used because glibc treats it
        // as already closed and fclose() fails without setting errno.
        FILE_FD(fp) = -2;
    }
#endif
    if (rc == 0) {
        lua_pushboolean(L, 1);
        return 1;
    }
    lua_pushboolean(L, 0);
    lua_errno_new(L, errno, "close");
    return 2;
}

LUALIB_API int luaopen_testcase_close(lua_State *L)
{
    lua_errno_loadlib(L);
    lua_pushcfunction(L, close_lua);
    return 1;
}
